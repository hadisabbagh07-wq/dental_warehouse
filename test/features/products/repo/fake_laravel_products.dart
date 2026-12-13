import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_response_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_response_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_search.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:dio/dio.dart';

/// A small stand-in for the Laravel catalog endpoints
/// (docs/api_contract.md): it decodes the query string the app sends and
/// leaves `wholesale_usd_cents` out without `view_wholesale_price`.
final class FakeLaravelProducts implements HttpClientAdapter {
  new({required this.permissions, this.pageSize = 20});

  Set<Permission> permissions;
  final int pageSize;
  bool offline = false;

  /// Overrides the next answers with this status (for example 500).
  int? failWith;

  /// Merged into every product sent (to send bad data on purpose).
  Map<String, Object?> patch = const {};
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
    if (failWith case final status?) return _json(status, {'message': '!'});
    final segments = Uri.parse(options.path).pathSegments;
    return switch (segments) {
      ['products'] => _list(options.queryParameters),
      ['products', 'by-code'] => _byCode(
        options.queryParameters['code'] as String? ?? '',
      ),
      ['products', final id] => _one(int.tryParse(id)),
      ['catalog', 'filters'] => _json(
        200,
        CatalogFiltersResponseModel.fromFilters(fakeCatalogFilters).toJson(),
      ),
      _ => _json(404, {'message': 'not found'}),
    };
  }

  Map<String, Object?> _row(ProductModel p) {
    final json = {...ProductResponseModel.fromProduct(p).toJson(), ...patch};
    if (!permissions.contains(Permission.viewWholesalePrice)) {
      json.remove('wholesale_usd_cents');
    }
    return json;
  }

  ResponseBody _list(Map<String, dynamic> q) {
    List<Object?> list(String key) => (q[key] as List<Object?>?) ?? const [];
    final query = CatalogQueryModel(
      text: q['q'] as String? ?? '',
      categories: {for (final id in list('category[]')) CategoryId(id! as int)},
      brands: {for (final id in list('brand[]')) BrandId(id! as int)},
      stock: {
        for (final s in list('stock[]'))
          switch (s) {
            'in' => StockStatus.inStock,
            'low' => StockStatus.low,
            _ => StockStatus.out,
          },
      },
      barcode: switch (q['barcode']) {
        'has' => BarcodeFilter.has,
        'none' => BarcodeFilter.none,
        _ => BarcodeFilter.any,
      },
      page: q['page'] as int? ?? 1,
    );
    final page = searchCatalog(fakeProducts, query, pageSize: pageSize);
    return _json(200, {
      'data': [for (final p in page.products) _row(p)],
      'meta': {
        'current_page': page.page,
        'last_page': page.hasMore ? page.page + 1 : page.page,
        'total': page.total,
      },
    });
  }

  ResponseBody _one(int? id) {
    final p = fakeProducts.where((p) => p.id.value == id).firstOrNull;
    return p == null
        ? _json(404, {'message': 'not found'})
        : _json(200, {'data': _row(p)});
  }

  ResponseBody _byCode(String code) {
    final p = fakeProducts
        .where((p) => productHasCode(p, ProductCode.parse(code)))
        .firstOrNull;
    return p == null
        ? _json(404, {'message': 'لا يوجد', 'code': 'product_not_found'})
        : _json(200, {'data': _row(p)});
  }

  static ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
