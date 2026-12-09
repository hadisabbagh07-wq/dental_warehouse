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
}

/// The categories and brands to filter the catalog by.
abstract interface class CatalogFiltersRepo {
  Future<ApiResult<CatalogFiltersModel>> filters();
}
