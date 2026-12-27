import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/data/requests/photo_parts.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:dio/dio.dart';

/// [ProductPhotosRepo] over Laravel. The changed product replaces the one
/// in [ProductsCache].
final class ProductPhotosRepoImpl implements ProductPhotosRepo {
  new(this._api, this._cache);

  final CatalogWebServices _api;
  final ProductsCache _cache;

  @override
  Future<ApiResult<ProductModel>> add(
    int productId,
    List<PickedPhoto> photos,
  ) => _save(
    () => _api.addImages(
      productId,
      FormData.fromMap({'_method': 'PATCH'})..files.addAll(photoParts(photos)),
      RequestConfiguration.upload(),
    ),
  );

  @override
  Future<ApiResult<ProductModel>> arrange(int productId, List<int> imageIds) =>
      _save(
        () => _api.arrangeImages(productId, {
          'order': imageIds,
          'primary_id': ?imageIds.firstOrNull,
        }),
      );

  @override
  Future<ApiResult<ProductModel>> delete(int productId, int imageId) =>
      _save(() => _api.deleteImage(productId, imageId));

  Future<ApiResult<ProductModel>> _save(
    Future<BaseResponse<ProductModel>> Function() call,
  ) async {
    final result = await apiCall(call);
    if (result case Failure(:final error)) return Failure(error);
    final checked = await ErrorHandler.guard(
      () async => result.dataOrNull!..validate(),
    );
    if (checked case Success(:final data)) await _cache.saveProducts([data]);
    return checked;
  }
}
