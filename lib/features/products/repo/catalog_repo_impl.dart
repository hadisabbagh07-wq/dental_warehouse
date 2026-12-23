import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/decode_error.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_row_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';

/// [CatalogReader] over the Laravel endpoints (docs/api_contract.md).
///
/// Every successful answer is saved in [ProductsCache]. When the network
/// is down (no connection or timeout) the cache answers instead. Other
/// failures (server error, 401, 403, 404) are returned as they are.
final class CatalogRepoImpl implements CatalogReader {
  new(this._api, this._cache, {this._log});

  final CatalogWebServices _api;
  final ProductsCache _cache;

  /// Debug builds only: says which field of which product could not be
  /// read. Never a value of the response.
  final void Function(String line)? _log;

  static bool _offline(ApiError e) =>
      e.type == ApiErrorType.network || e.type == ApiErrorType.timeout;

  @override
  Future<ApiResult<ProductsPageModel>> products(
    ProductsQueryRequest query,
  ) async {
    final result = await apiCall(() => _api.products(query.toJson()));
    switch (result) {
      case Success(:final data):
        final items = <ProductModel>[];
        ApiError? unreadable;
        for (final (i, row) in data.items.indexed) {
          switch (await _decode(row, i)) {
            case Success(:final data):
              items.add(data);
            case Failure(:final error):
              unreadable = error;
          }
        }
        if (items.isEmpty && unreadable != null) return Failure(unreadable);
        await _cache.saveProducts(items);
        return Success(
          ProductsPageModel(
            // Inactive products are hidden (ADR-0005); the page keeps the
            // server's pagination.
            items: [
              for (final p in items)
                if (p.isActive) p,
            ],
            pagination: data.pagination,
            unreadable: data.items.length - items.length,
          ),
        );
      case Failure(:final error) when _offline(error):
        final cached = _cache.cachedProducts();
        if (cached == null) return Failure(error);
        return Success(
          searchProducts(cached.products, query, cachedAt: cached.savedAt),
        );
      case Failure(:final error):
        return Failure(error);
    }
  }

  /// Row [index] of `GET /products`.
  Future<ApiResult<ProductModel>> _decode(ProductRowModel row, int index) =>
      ErrorHandler.guard(() async {
        try {
          return ProductModel.fromJson(row.json)..validate();
        } on Object catch (e) {
          final problem = describeDecodeError(e, row.json);
          _log?.call('GET /products items[$index].$problem');
          rethrow;
        }
      });

  @override
  Future<ApiResult<ProductHitsModel>> search(
    String text, {
    int limit = 20,
    PriceTier tier = PriceTier.first,
  }) async {
    final q = text.trim();
    if (q.isEmpty) return const Success(ProductHitsModel([]));
    final result = await apiCall(
      () => _api.search(q, limit: limit, priceTier: tier.name),
    );
    switch (result) {
      case Success(:final data):
        final checked = await ErrorHandler.guard(
          () async => [for (final item in data) item..validate()],
        );
        if (checked case Failure(:final error)) return Failure(error);
        final known = {
          for (final p in _cache.cachedProducts()?.products ?? <ProductModel>[])
            if (p.isActive) p.id: p,
        };
        return Success(
          ProductHitsModel([
            for (final item in checked.dataOrNull!)
              if (item.isActive)
                if (known[item.id] case final p?)
                  KnownProductHit(p)
                else
                  SearchOnlyHit(item),
          ]),
        );
      case Failure(:final error) when _offline(error):
        final cached = _cache.cachedProducts();
        if (cached == null) return Failure(error);
        return Success(
          hitsFromCatalog(cached.products, q, limit, cachedAt: cached.savedAt),
        );
      case Failure(:final error):
        return Failure(error);
    }
  }

  @override
  Future<ApiResult<ProductModel>> product(int id) => _one(
    () => _api.product(id),
    (cached) => cached.where((p) => p.id == id).firstOrNull,
  );

  @override
  Future<ApiResult<ProductModel>> byCode(String code) {
    final wanted = code.trim();
    if (wanted.isEmpty) {
      return Future.syncValue(const Failure(CatalogReader.misreadError));
    }
    return _one(
      () => _api.byBarcode(Uri.encodeComponent(wanted)),
      (cached) => productWithCode(cached, wanted),
    );
  }

  Future<ApiResult<ProductModel>> _one(
    Future<BaseResponse<ProductModel>> Function() call,
    ProductModel? Function(List<ProductModel> cached) fromCache,
  ) async {
    final result = await apiCall(call);
    switch (result) {
      case Success(:final data):
        final checked = await ErrorHandler.guard(() async => data.validate());
        if (checked case Failure(:final error)) return Failure(error);
        await _cache.saveProducts([data]);
        return _activeOnly(data);
      case Failure(:final error) when _offline(error):
        final cached = _cache.cachedProducts();
        final hit = cached == null ? null : fromCache(cached.products);
        return hit == null ? Failure(error) : _activeOnly(hit);
      case Failure(:final error):
        return Failure(error);
    }
  }

  static ApiResult<ProductModel> _activeOnly(ProductModel p) =>
      p.isActive ? Success(p) : const Failure(CatalogReader.notFoundError);

  @override
  Future<ApiResult<List<CategoryTreeModel>>> categories() async {
    final result = await apiCall(_api.categoryTree);
    switch (result) {
      case Success(:final data):
        await _cache.saveCategories(data);
        return result;
      case Failure(:final error) when _offline(error):
        final cached = _cache.cachedCategories();
        return cached == null ? result : Success(cached);
      case Failure():
        return result;
    }
  }

  @override
  Future<List<String>> manufacturers() async =>
      manufacturersOf(_cache.cachedProducts()?.products ?? const []);
}
