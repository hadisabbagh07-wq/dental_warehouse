import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';

/// Adds products (admin; `POST /products`). Kept apart from
/// `CatalogReader` so the screens every role uses never see it.
///
/// A worker gets `403 forbidden`; bad fields (a product code already
/// used, missing prices) are `422 validation_failed` with field errors
/// under the Laravel keys. The cost is sent once and never read back.
abstract interface class ProductsWriter {
  /// The product as the server saved it.
  Future<ApiResult<ProductModel>> create(CreateProductRequest request);

  /// The product that already uses [barcode], as its barcode or its
  /// product code (`GET /products/barcode/{code}`); null when it is free.
  /// Always asks the server, never the cache, and unlike
  /// `CatalogReader.byCode` it also answers an inactive product: its
  /// barcode is taken too.
  Future<ApiResult<ProductModel?>> barcodeOwner(String barcode);
}
