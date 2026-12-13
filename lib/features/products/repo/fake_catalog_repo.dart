import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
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
  }) : _products = [...(seed ?? fakeCatalog)],
       _categories = categories ?? fakeCategoryTree;

  final List<ProductModel> _products;
  final List<CategoryTreeModel> _categories;
  final Duration latency;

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
    return Success(searchProducts(_products, query));
  }

  @override
  Future<ApiResult<ProductModel>> product(int id) async {
    if (await _call() case final failure?) return Failure(failure);
    return _found(_products.where((p) => p.id == id).firstOrNull);
  }

  @override
  Future<ApiResult<ProductModel>> byCode(String code) async {
    if (code.trim().isEmpty) return const Failure(CatalogReader.misreadError);
    if (await _call() case final failure?) return Failure(failure);
    return _found(productWithCode(_products, code));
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
