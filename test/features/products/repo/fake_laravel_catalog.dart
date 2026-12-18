import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';
import 'package:dio/dio.dart';

/// A stand-in for the Laravel catalog endpoints (docs/api_contract.md):
/// the envelope, the query string, `/products/barcode/{code}`, and
/// inactive products sent as they are (the app hides them). With [cost],
/// products carry `prices.cost` as Laravel sends it to admins.
final class FakeLaravelCatalog implements HttpClientAdapter {
  new({List<ProductModel>? products, this.cost = false})
    : products = products ?? fakeCatalog;

  final List<ProductModel> products;
  final bool cost;
  bool offline = false;

  /// Overrides the next answers with this status (for example 500).
  int? failWith;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    if (failWith case final status?) {
      return _json(status, {'error_code': 'server_error'}, message: 'خطأ');
    }
    final segments = options.uri.pathSegments;
    return switch (segments) {
      ['products'] => _list(options.uri.queryParameters),
      ['products', 'search'] => _search(options.uri.queryParameters),
      ['products', 'barcode', final code] => _one(
        productWithCode(products, code),
      ),
      ['products', final id] => _one(
        products.where((p) => '${p.id}' == id).firstOrNull,
      ),
      ['categories'] => _json(200, [
        for (final CategoryTreeModel c in fakeCategoryTree) c.toJson(),
      ]),
      _ => _json(404, {'error_code': 'not_found'}, message: 'Not found'),
    };
  }

  ResponseBody _list(Map<String, String> query) {
    // Laravel does not filter on is_active for the list: it sends inactive
    // products too, so the app must hide them itself.
    final request = ProductsQueryRequest.fromJson({
      ...query,
      'category_id': ?int.tryParse(query['category_id'] ?? ''),
      'page': int.tryParse(query['page'] ?? '') ?? 1,
      'per_page': ?int.tryParse(query['per_page'] ?? ''),
    });
    final everyone = [for (final p in products) ProductModelActive.asActive(p)];
    final page = searchProducts(everyone, request);
    final ids = {for (final p in page.items) p.id};
    return _json(200, {
      'items': [
        for (final p in products)
          if (ids.contains(p.id)) _product(p),
      ],
      'pagination': {
        'current_page': page.pagination.currentPage,
        'last_page': page.pagination.lastPage,
        'per_page': page.pagination.perPage,
        'total': page.pagination.total,
      },
    });
  }

  /// `/products/search`: `q` required (422), a plain list, one price
  /// (the first, no `price_tier` sent), no category; inactive rows too.
  ResponseBody _search(Map<String, String> query) {
    final q = query['q']?.trim() ?? '';
    if (q.isEmpty) {
      return _json(422, {
        'error_code': 'validation_failed',
        'errors': {
          'q': ['حقل البحث مطلوب.'],
        },
      }, message: 'حقل البحث مطلوب.');
    }
    final limit = int.tryParse(query['limit'] ?? '') ?? 20;
    final everyone = [for (final p in products) ProductModelActive.asActive(p)];
    final ids = {
      for (final hit in hitsFromCatalog(everyone, q, limit).hits) hit.id,
    };
    return _json(200, [
      for (final p in products)
        if (ids.contains(p.id))
          jsonDecode(jsonEncode(FakeCatalogRepo.searchItemOf(p).toJson())),
    ]);
  }

  ResponseBody _one(ProductModel? p) => p == null
      ? _json(404, {
          'error_code': 'product_not_found',
        }, message: 'المنتج غير موجود.')
      : _json(200, _product(p));

  Map<String, Object?> _product(ProductModel p) {
    final json = jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>;
    if (cost) {
      (json['prices']! as Map<String, Object?>)['cost'] = {
        'usd': 0.5,
        'syp': 6500,
      };
    }
    return json;
  }

  static ResponseBody _json(int status, Object? data, {String message = ''}) =>
      ResponseBody.fromString(
        jsonEncode({
          'success': status < 400,
          'code': status,
          'message': message,
          'data': data,
        }),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

/// Test-only: the same product marked active, so the fake server's search
/// keeps inactive rows like Laravel does.
extension ProductModelActive on ProductModel {
  static ProductModel asActive(ProductModel p) => ProductModel(
    id: p.id,
    name: p.name,
    productCode: p.productCode,
    manufacturer: p.manufacturer,
    barcode: p.barcode,
    description: p.description,
    imageUrl: p.imageUrl,
    category: p.category,
    prices: p.prices,
    stockQuantity: p.stockQuantity,
    minStockAlert: p.minStockAlert,
    isLowStock: p.isLowStock,
    createdAt: p.createdAt,
  );
}
