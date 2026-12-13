import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_cache.dart';
import 'package:dental_warehouse/features/products/repo/catalog_search.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:dental_warehouse/features/products/web_services/products_web_services.dart';

/// [ProductsReader] and [CatalogFiltersRepo] over the Laravel endpoints.
///
/// Every successful answer is saved in [CatalogCache]. When the network is
/// down (no connection or timeout) the cached catalog answers instead, with
/// `cachedAt` set so the screen can say how old it is. Other failures
/// (server error, 401, 403) are returned as they are.
final class ProductsRepoImpl implements ProductsReader, CatalogFiltersRepo {
  new(this._api, this._cache, {this.pageSize = 20});

  final ProductsWebServices _api;
  final CatalogCache _cache;

  /// Page size of the offline search (the server pages online).
  final int pageSize;

  static bool _offline(ApiError e) =>
      e.type == ApiErrorType.network || e.type == ApiErrorType.timeout;

  @override
  Future<ApiResult<ProductPageModel>> list(CatalogQueryModel query) async {
    final text = query.text.trim();
    final result = await ErrorHandler.guard(
      () async => (await _api.list(
        query: text.isEmpty ? null : text,
        categories: _ids(query.categories.map((c) => c.value)),
        brands: _ids(query.brands.map((b) => b.value)),
        stock: query.stock.isEmpty
            ? null
            : [
                for (final s in StockStatus.values)
                  if (query.stock.contains(s)) stockParam(s),
              ],
        barcode: switch (query.barcode) {
          BarcodeFilter.any => null,
          BarcodeFilter.has => 'has',
          BarcodeFilter.none => 'none',
        },
        page: query.page,
      )).toPage(),
    );
    switch (result) {
      case Success(:final data):
        await _cache.saveProducts(data.products);
        return result;
      case Failure(:final error) when _offline(error):
        final cached = _cache.cachedProducts();
        if (cached == null) return result;
        return Success(
          searchCatalog(
            cached.products,
            query,
            pageSize: pageSize,
            cachedAt: cached.savedAt,
          ),
        );
      case Failure():
        return result;
    }
  }

  @override
  Future<ApiResult<ProductModel>> get(ProductId id) async {
    final result = await ErrorHandler.guard(
      () async => (await _api.get(id.value)).data.toProduct(),
    );
    switch (result) {
      case Success(:final data):
        await _cache.saveProducts([data]);
        return result;
      case Failure(:final error) when _offline(error):
        final cached = _cache
            .cachedProducts()
            ?.products
            .where((p) => p.id == id)
            .firstOrNull;
        return cached == null ? result : Success(cached);
      case Failure():
        return result;
    }
  }

  @override
  Future<ApiResult<ProductModel>> byCode(ProductCode code) async {
    if (code is InvalidProductCode) return const Failure(misreadError);
    final result = await ErrorHandler.guard(
      () async => (await _api.byCode(code.value)).data.toProduct(),
    );
    switch (result) {
      case Success(:final data):
        await _cache.saveProducts([data]);
        return result;
      case Failure(:final error) when _offline(error):
        final cached = _cache
            .cachedProducts()
            ?.products
            .where((p) => productHasCode(p, code))
            .firstOrNull;
        return cached == null ? result : Success(cached);
      case Failure():
        return result;
    }
  }

  /// A scan that cannot be a real code (`InvalidProductCode`).
  static const misreadError = ApiError(
    ApiErrorType.validation,
    code: ProductCodeErrors.misread,
  );

  @override
  Future<ApiResult<CatalogFiltersModel>> filters() async {
    final result = await ErrorHandler.guard(
      () async => (await _api.filters()).toFilters(),
    );
    switch (result) {
      case Success(:final data):
        await _cache.saveFilters(data);
        return result;
      case Failure(:final error) when _offline(error):
        final cached = _cache.cachedFilters();
        return cached == null ? result : Success(cached);
      case Failure():
        return result;
    }
  }

  static List<int>? _ids(Iterable<int> ids) {
    final list = ids.toList()..sort();
    return list.isEmpty ? null : list;
  }

  /// The API's name for a stock status: `in`, `low`, `out`.
  static String stockParam(StockStatus s) => switch (s) {
    StockStatus.inStock => 'in',
    StockStatus.low => 'low',
    StockStatus.out => 'out',
  };
}
