import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';

/// Reads the catalog. Every role. `ProductsWriter` (add/edit products and
/// base prices) comes with the Admin product-editing phase.
///
/// Prices carry wholesale only for users with `viewWholesalePrice`: the
/// server leaves it out for everyone else.
abstract interface class ProductsReader {
  /// One page of products matching [query]. When offline, the last
  /// products seen online, searched on the device (`cachedAt` is set).
  Future<ApiResult<ProductPageModel>> list(CatalogQueryModel query);

  /// `ApiErrorType.notFound` when the product does not exist.
  Future<ApiResult<ProductModel>> get(ProductId id);

  /// The product whose manufacturer barcode or internal label is [code]
  /// (`GET /products/by-code?code=`). `ApiErrorType.notFound` (code
  /// `product_not_found`) when none matches; an [InvalidProductCode] is a
  /// misread and fails with `ApiErrorType.validation` without a request.
  /// When offline, the cached catalog answers.
  Future<ApiResult<ProductModel>> byCode(ProductCode code);
}

/// Error codes of [ProductsReader.byCode].
abstract final class ProductCodeErrors {
  static const notFound = 'product_not_found';
  static const misread = 'misread_code';
}

/// True when [product] carries [code], comparing GTINs in the form the
/// scanner sends (UPC-A as EAN-13). The fake repo and the offline cache
/// use it; the server applies the same rule.
bool productHasCode(ProductModel product, ProductCode code) {
  if (code is InvalidProductCode) return false;
  final value = code.value;
  if (product.internalCode == value) return true;
  final barcode = product.barcode;
  if (barcode == null) return false;
  return barcode == value || ProductCode.parse(barcode).value == value;
}

/// The categories and brands to filter the catalog by.
abstract interface class CatalogFiltersRepo {
  Future<ApiResult<CatalogFiltersModel>> filters();
}
