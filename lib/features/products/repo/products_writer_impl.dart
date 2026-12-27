import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:dio/dio.dart';

/// [ProductsWriter] over `POST /products`. Sent once (never retried: a
/// retry could add the product twice). The new product joins
/// [ProductsCache] so search finds it at once.
final class ProductsWriterImpl implements ProductsWriter {
  new(this._api, this._cache);

  final CatalogWebServices _api;
  final ProductsCache _cache;

  @override
  Future<ApiResult<ProductModel>> create(CreateProductRequest request) async {
    final result = await apiCall(() => _api.create(_form(request)));
    if (result case Failure(:final error)) return Failure(error);
    final checked = await ErrorHandler.guard(
      () async => result.dataOrNull!..validate(),
    );
    if (checked case Success(:final data)) await _cache.saveProducts([data]);
    return checked;
  }

  @override
  Future<ApiResult<ProductModel?>> barcodeOwner(String barcode) async =>
      switch (await apiCall(
        () => _api.byBarcode(Uri.encodeComponent(barcode.trim())),
      )) {
        Success(:final data) => Success(data),
        Failure(:final error) when error.type == ApiErrorType.notFound =>
          const Success(null),
        Failure(:final error) => Failure(error),
      };

  /// The text fields, plus the main photo as the file `image` when there is
  /// one. The server takes no more yet (docs/api_contract.md follow-up 13).
  static FormData _form(CreateProductRequest request) {
    final form = FormData.fromMap(request.toFields());
    if (request.images.firstOrNull case final photo?) {
      form.files.add(
        MapEntry(
          'image',
          MultipartFile.fromBytes(photo.bytes, filename: photo.fileName),
        ),
      );
    }
    return form;
  }
}
