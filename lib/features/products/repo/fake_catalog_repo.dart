import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';

/// In-memory Laravel catalog with the same contract as `CatalogRepoImpl`
/// (shared contract tests): same search rules, same error codes, inactive
/// products hidden.
final class FakeCatalogRepo implements CatalogReader {
  new({
    List<ProductModel>? seed,
    List<CategoryTreeModel>? categories,
    this.latency = const Duration(milliseconds: 400),
    this._cachedIds,
  }) : _products = [...(seed ?? fakeCatalog)],
       _categories = categories ?? fakeCategoryTree;

  final List<ProductModel> _products;
  final List<CategoryTreeModel> _categories;
  final Duration latency;

  /// The products this device has cached, which [search] shows in full
  /// like `CatalogRepoImpl`. Null: all of them (a device that has opened
  /// the catalog). Products served by [products], [product] and [byCode]
  /// join it.
  final Set<int>? _cachedIds;

  bool _isCached(int id) => _cachedIds?.contains(id) ?? true;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  Future<ApiError?> _call() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return offline ? const ApiError(ApiErrorType.network) : null;
  }

  static ApiResult<ProductModel> _found(ProductModel? p) =>
      p != null && p.isActive
      ? Success(p)
      : const Failure(CatalogReader.notFoundError);

  @override
  Future<ApiResult<ProductsPageModel>> products(
    ProductsQueryRequest query,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    final page = searchProducts(_products, query);
    _cachedIds?.addAll(page.items.map((p) => p.id));
    return Success(page);
  }

  @override
  Future<ApiResult<ProductHitsModel>> search(
    String text, {
    int limit = 20,
  }) async {
    if (text.trim().isEmpty) return const Success(ProductHitsModel([]));
    if (await _call() case final failure?) return Failure(failure);
    final matches = hitsFromCatalog(_products, text.trim(), limit);
    return Success(
      ProductHitsModel([
        for (final hit in matches.hits)
          if (hit case KnownProductHit(:final product)
              when !_isCached(product.id))
            SearchOnlyHit(searchItemOf(product))
          else
            hit,
      ]),
    );
  }

  /// What `GET /products/search` sends for [p] without a `price_tier`:
  /// the first price, no category.
  static ProductSearchItemModel searchItemOf(ProductModel p) =>
      ProductSearchItemModel(
        id: p.id,
        name: p.name,
        productCode: p.productCode,
        manufacturer: p.manufacturer,
        barcode: p.barcode,
        imageUrl: p.imageUrl,
        price: SearchPriceModel(
          tier: PriceTier.first,
          tierLabel: 'السعر الأول',
          usd: p.prices.first.usd,
          syp: p.prices.first.syp,
        ),
        stockQuantity: p.stockQuantity,
        isLowStock: p.isLowStock,
        isActive: p.isActive,
      );

  @override
  Future<ApiResult<ProductModel>> product(int id) async {
    if (await _call() case final failure?) return Failure(failure);
    return _seen(_found(_products.where((p) => p.id == id).firstOrNull));
  }

  @override
  Future<ApiResult<ProductModel>> byCode(String code) async {
    if (code.trim().isEmpty) return const Failure(CatalogReader.misreadError);
    if (await _call() case final failure?) return Failure(failure);
    return _seen(_found(productWithCode(_products, code)));
  }

  ApiResult<ProductModel> _seen(ApiResult<ProductModel> result) {
    if (result case Success(:final data)) _cachedIds?.add(data.id);
    return result;
  }

  @override
  Future<ApiResult<List<CategoryTreeModel>>> categories() async {
    if (await _call() case final failure?) return Failure(failure);
    return Success(_categories);
  }

  @override
  Future<List<String>> manufacturers() async => manufacturersOf([
    for (final p in _products)
      if (p.isActive) p,
  ]);
}
