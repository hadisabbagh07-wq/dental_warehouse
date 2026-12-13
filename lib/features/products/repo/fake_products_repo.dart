import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_search.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';

/// In-memory catalog that answers like the server: same search rules, same
/// error codes, and no wholesale price for users without
/// `viewWholesalePrice`.
final class FakeProductsRepo implements ProductsReader, CatalogFiltersRepo {
  new({
    required this._permissions,
    List<ProductModel>? seed,
    this._filters = fakeCatalogFilters,
    this.latency = const Duration(milliseconds: 400),
    this.pageSize = 20,
  }) : _products = [...(seed ?? fakeProducts)];

  final PermissionsLookup _permissions;
  final List<ProductModel> _products;
  final CatalogFiltersModel _filters;
  final Duration latency;
  final int pageSize;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  static const _notFound = ApiError(ApiErrorType.notFound, statusCode: 404);

  Future<ApiError?> _call() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return offline ? const ApiError(ApiErrorType.network) : null;
  }

  Future<ProductModel> _visible(ProductModel p) async =>
      (await _permissions()).contains(Permission.viewWholesalePrice)
      ? p
      : p.copyWith(prices: p.prices.withoutWholesale());

  /// The product as stored, cost included, with no latency or permission
  /// check. Only for other fakes that play the server (`FakeInvoicesRepo`).
  ProductModel? peek(ProductId id) =>
      _products.where((p) => p.id == id).firstOrNull;

  /// Lowers the stock of [id] by [quantity], as a saved sale does on the
  /// server. Only for other fakes that play the server.
  void takeStock(ProductId id, int quantity) {
    final i = _products.indexWhere((p) => p.id == id);
    if (i < 0) return;
    _products[i] = _products[i].copyWith(
      stockQuantity: _products[i].stockQuantity - quantity,
    );
  }

  @override
  Future<ApiResult<ProductPageModel>> list(CatalogQueryModel query) async {
    if (await _call() case final failure?) return Failure(failure);
    final page = searchCatalog(_products, query, pageSize: pageSize);
    return Success(
      page.copyWith(
        products: [for (final p in page.products) await _visible(p)],
      ),
    );
  }

  @override
  Future<ApiResult<ProductModel>> get(ProductId id) async {
    if (await _call() case final failure?) return Failure(failure);
    final product = _products.where((p) => p.id == id).firstOrNull;
    if (product == null) return const Failure(_notFound);
    return Success(await _visible(product));
  }

  @override
  Future<ApiResult<ProductModel>> byCode(ProductCode code) async {
    if (code is InvalidProductCode) {
      return const Failure(
        ApiError(ApiErrorType.validation, code: ProductCodeErrors.misread),
      );
    }
    if (await _call() case final failure?) return Failure(failure);
    final product = _products.where((p) => productHasCode(p, code)).firstOrNull;
    if (product == null) {
      return const Failure(
        ApiError(
          ApiErrorType.notFound,
          statusCode: 404,
          code: ProductCodeErrors.notFound,
        ),
      );
    }
    return Success(await _visible(product));
  }

  @override
  Future<ApiResult<CatalogFiltersModel>> filters() async {
    if (await _call() case final failure?) return Failure(failure);
    return Success(_filters);
  }
}
