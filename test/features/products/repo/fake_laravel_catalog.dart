import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart' show expect, hasLength;

/// A stand-in for the Laravel catalog endpoints (docs/api_contract.md):
/// the envelope, the query string, `/products/barcode/{code}`, and
/// inactive products sent as they are (the app hides them). With [cost],
/// products carry `prices.cost` as Laravel sends it to admins.
final class FakeLaravelCatalog implements HttpClientAdapter {
  new({List<ProductModel>? products, this.cost = false})
    : products = [...(products ?? fakeCatalog)];

  final List<ProductModel> products;
  final bool cost;
  bool offline = false;

  /// Who sends `POST /products`: an admin, or a worker (`403`).
  bool admin = true;

  /// The multipart fields of the last `POST /products`.
  Map<String, String>? createdFields;

  /// The files of the last `POST /products` (the photo is `image`).
  List<MapEntry<String, MultipartFile>> createdFiles = const [];

  /// Plays `POST /products` with the fake's rules (same codes, same
  /// conversion); the new product joins [products].
  late final FakeCatalogRepo _writer = FakeCatalogRepo(
    seed: products,
    latency: Duration.zero,
    canAddProducts: () => admin,
  );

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
    if (options.method == 'POST' && segments.join('/') == 'products') {
      return await _create(options.data! as FormData);
    }
    if (segments case ['products', final id, ...final rest]
        when options.method != 'GET') {
      if (rest case ['stock']) return await _stock(options, int.parse(id));
      return await _photos(options, int.parse(id), rest);
    }
    return switch (segments) {
      ['products'] => _list(options.uri.queryParameters),
      ['products', 'search'] => _search(options.uri.queryParameters),
      ['products', 'barcode', final code] => _one(
        productWithCode(products, code),
      ),
      ['products', final id] => _one(
        products.where((p) => '${p.id}' == id).firstOrNull,
      ),
      ['units'] => _json(200, [for (final u in fakeUnits) u.toJson()]),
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
  /// (of `price_tier`, default first), no category; inactive rows too.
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
    final tier = PriceTier.values.byName(query['price_tier'] ?? 'first');
    final everyone = [for (final p in products) ProductModelActive.asActive(p)];
    final ids = {
      for (final hit in hitsFromCatalog(everyone, q, limit).hits) hit.id,
    };
    return _json(200, [
      for (final p in products)
        if (ids.contains(p.id))
          jsonDecode(
            jsonEncode(FakeCatalogRepo.searchItemOf(p, tier).toJson()),
          ),
    ]);
  }

  Future<ResponseBody> _create(FormData form) async {
    final f = createdFields = {for (final e in form.fields) e.key: e.value};
    createdFiles = [...form.files];
    final currency = MoneyCurrency.values.byName(f['price_currency']!);
    MoneyValue amount(String key) =>
        MoneyValue.parse(f[key], currency.currency);
    int? count(String key) => int.tryParse(f[key] ?? '');
    final result = await _writer.create(
      CreateProductRequest(
        name: f['name']!,
        categoryId: int.parse(f['category_id']!),
        priceCurrency: currency,
        costPrice: amount('cost_price'),
        firstPrice: amount('first_price'),
        secondPrice: amount('second_price'),
        productCode: f['product_code'],
        manufacturer: f['manufacturer'],
        barcode: f['barcode'],
        description: f['description'],
        initialStock: count('initial_stock'),
        minStockAlert: count('min_stock_alert'),
        recognitionTexts: [
          for (var i = 0; f['recognition_texts[$i]'] != null; i++)
            f['recognition_texts[$i]']!,
        ],
        units: [
          for (var i = 0; f['units[$i][unit_id]'] != null; i++)
            UnitDefinition(
              unitId: int.parse(f['units[$i][unit_id]']!),
              factor: int.parse(f['units[$i][factor]']!),
              firstPrice: f['units[$i][first_price]'] == null
                  ? null
                  : amount('units[$i][first_price]'),
              secondPrice: f['units[$i][second_price]'] == null
                  ? null
                  : amount('units[$i][second_price]'),
              barcode: f['units[$i][barcode]'],
            ),
        ],
      ),
    );
    return switch (result) {
      Success(:final data) => _added(data),
      Failure(:final error) => _json(error.statusCode ?? 500, {
        'error_code': error.code,
        if (error.fieldErrors.isNotEmpty) 'errors': error.fieldErrors,
      }, message: error.message ?? ''),
    };
  }

  /// `POST /products/{id}` (`_method=PATCH`, `images[]`),
  /// `PATCH /products/{id}/images` and `DELETE …/images/{image}`.
  Future<ResponseBody> _photos(
    RequestOptions options,
    int id,
    List<String> rest,
  ) async {
    final result = switch ((options.method, rest)) {
      ('POST', []) => await _addPhotos(id, options.data! as FormData),
      ('PATCH', []) => await _patch(id, options.data! as Map),
      ('PATCH', ['images']) => await _writer.arrange(id, [
        ...((options.data! as Map)['order'] as List).cast<int>(),
      ]),
      ('DELETE', ['images', final image]) => await _writer.delete(
        id,
        int.parse(image),
      ),
      _ => const Failure<ProductModel>(
        ApiError(ApiErrorType.notFound, statusCode: 404, code: 'not_found'),
      ),
    };
    switch (result) {
      case Success(:final data):
        // The warnings belong to this answer, not to the product.
        products[products.indexWhere((p) => p.id == id)] =
            ProductModel.fromJson(data.toJson());
        return _json(200, _product(data));
      case Failure(:final error):
        return _json(error.statusCode ?? 500, {
          'error_code': error.code,
          if (error.fieldErrors.isNotEmpty) 'errors': error.fieldErrors,
        }, message: error.message ?? '');
    }
  }

  UnitDefinition _definition(Map<String, Object?> row, int id) {
    final currency = products.singleWhere((p) => p.id == id).priceCurrency!;
    MoneyValue? price(String key) =>
        row[key] == null ? null : MoneyValue.parse(row[key], currency);
    expect(row['is_base'], row['factor'] == 1);
    return UnitDefinition(
      unitId: row['unit_id']! as int,
      factor: row['factor']! as int,
      firstPrice: price('first_price'),
      secondPrice: price('second_price'),
      barcode: row['barcode'] as String?,
    );
  }

  /// `PATCH /products/{id}`: `barcode`, or `units` as the whole list (v15:
  /// a unit left out is removed, a field left out stays as it is).
  Future<ApiResult<ProductModel>> _patch(int id, Map<Object?, Object?> body) {
    if (body['units'] case final List<Object?> rows) {
      final units = rows.cast<Map<String, Object?>>();
      if (units.any((row) => row.containsKey('first_price')) ||
          !units.any((row) => row.containsKey('barcode'))) {
        return _writer.setUnits(id, [
          for (final row in units) _definition(row, id),
        ]);
      }
      final now = products.singleWhere((p) => p.id == id).units;
      expect(
        [for (final row in units) row['unit_id']],
        [for (final unit in now) unit.unitId],
      );
      final changed = units.singleWhere((row) => row.containsKey('barcode'));
      return _writer.setBarcode(
        id,
        changed['barcode'] as String?,
        unitId: changed['unit_id']! as int,
      );
    }
    if (body['recognition_texts'] case final List<Object?> texts) {
      expect(body, hasLength(1));
      return _writer.setRecognitionTexts(id, texts.cast<String>());
    }
    return _writer.setBarcode(id, body['barcode'] as String?);
  }

  /// `POST /products/{id}/stock` answers the movement, not the product.
  Future<ResponseBody> _stock(RequestOptions options, int id) async {
    final body = options.data! as Map;
    final result = await _writer.adjustStock(
      id,
      difference: body['quantity'] as int,
      note: body['note'] as String,
    );
    switch (result) {
      case Success(:final data):
        products[products.indexWhere(
          (p) => p.id == id,
        )] = (await _writer.latest(id))
            .dataOrNull!;
        return _json(201, {
          'id': 61,
          'product': {'id': id, 'name': 'منتج', 'stock_quantity': data},
          'quantity': body['quantity'],
          'type': body['type'],
          'note': body['note'],
        });
      case Failure(:final error):
        return _json(error.statusCode ?? 500, {
          'error_code': error.code,
        }, message: error.message ?? '');
    }
  }

  Future<ApiResult<ProductModel>> _addPhotos(int id, FormData form) {
    expect(form.fields.single.key, '_method');
    expect(form.fields.single.value, 'PATCH');
    expect(form.files.map((f) => f.key).toSet(), {'images[]'});
    return _writer.add(id, [
      for (final f in form.files)
        PickedPhoto(bytes: Uint8List(1), fileName: f.value.filename!),
    ]);
  }

  ResponseBody _added(ProductModel data) {
    products.add(data);
    return _json(201, _product(data), message: 'تمت الإضافة بنجاح.');
  }

  ResponseBody _one(ProductModel? p) => p == null
      ? _json(404, {
          'error_code': 'product_not_found',
        }, message: 'المنتج غير موجود.')
      : _json(200, _product(p));

  Map<String, Object?> _product(ProductModel p) {
    final json = jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>;
    if (p.warnings.isNotEmpty) {
      json['warnings'] = [
        for (final text in p.warnings)
          {
            'code': 'recognition_text_shared',
            'field': 'recognition_texts',
            'message': text,
          },
      ];
    }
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
    recognitionTexts: p.recognitionTexts,
  );
}
