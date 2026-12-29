import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dio/dio.dart';

/// A stand-in for the Laravel purchase endpoints: the envelope, the query
/// string, and the cost amounts Laravel sends to admins (`total`,
/// `unit_cost`, `line_total`), which the app must never read.
final class FakeLaravelPurchases implements HttpClientAdapter {
  new({this.catalog});

  /// Who calls: an admin, or a worker (`403`).
  bool admin = true;
  bool offline = false;
  final List<RequestOptions> requests = [];

  /// Null: the fake catalog.
  final List<ProductModel>? catalog;

  late final FakePurchasesRepo _server = FakePurchasesRepo(
    catalog: catalog,
    latency: Duration.zero,
    isAdmin: () => admin,
  );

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
    final q = options.uri.queryParameters;
    return switch (options.uri.pathSegments) {
      ['purchases'] when options.method == 'POST' => _send(
        await _server.create(_request(options.data! as Map<String, Object?>)),
        status: 201,
      ),
      ['purchases'] => _send(
        await _server.purchases(
          PurchasesQueryRequest(
            search: q['search'] ?? '',
            page: int.tryParse(q['page'] ?? '') ?? 1,
            perPage: int.tryParse(q['per_page'] ?? '') ?? 15,
          ),
        ),
      ),
      ['purchases', final id] => _send(
        await _server.purchase(int.tryParse(id) ?? 0),
      ),
      _ => _json(404, {'error_code': 'not_found'}, 'Not found'),
    };
  }

  /// The JSON body the app sent, read back the way Laravel would.
  static PurchaseRequest _request(Map<String, Object?> body) {
    final currency = MoneyCurrency.values.byName(body['currency']! as String);
    MoneyValue? amount(Object? v) =>
        v == null ? null : MoneyValue.parse(v, currency.currency);
    return PurchaseRequest(
      supplierName: body['supplier_name']! as String,
      supplierInvoiceNumber: body['supplier_invoice_number'] as String?,
      purchasedAt: switch (body['purchased_at']) {
        final String d => DateTime.parse(d),
        _ => null,
      },
      currency: currency,
      updateCostPrice: body['update_cost_price']! as bool,
      notes: body['notes'] as String?,
      items: [
        for (final i in body['items']! as List<Object?>)
          if (i case final Map<String, Object?> line)
            PurchaseLineRequest(
              productId: line['product_id'] as int?,
              productUnitId: line['product_unit_id'] as int?,
              barcode: line['barcode'] as String?,
              quantity: line['quantity']! as int,
              unitCost: amount(line['unit_cost'])!,
              firstPrice: amount(line['first_price']),
              secondPrice: amount(line['second_price']),
            ),
      ],
    );
  }

  static ResponseBody _send(ApiResult<Object?> result, {int status = 200}) =>
      switch (result) {
        Success(data: final PageData<PurchaseModel> page) => _json(
          200,
          _withCosts({
            'items': jsonDecode(jsonEncode(page.items)),
            'pagination': {
              'current_page': page.pagination.currentPage,
              'last_page': page.pagination.lastPage,
              'per_page': page.pagination.perPage,
              'total': page.pagination.total,
            },
          }),
          '',
        ),
        Success(:final data) => _json(
          status,
          _withCosts(jsonDecode(jsonEncode(data))),
          '',
        ),
        Failure(:final error) => _json(error.statusCode ?? 500, {
          'error_code': error.code,
          if (error.fieldErrors.isNotEmpty) 'errors': error.fieldErrors,
        }, error.message ?? ''),
      };

  /// Adds the cost amounts Laravel sends to admins.
  static Object? _withCosts(Object? json) {
    const money = {'usd': 160, 'syp': 21280};
    Map<String, Object?> purchase(Map<String, Object?> p) => {
      ...p,
      'total': money,
      if (p['items'] case final List<Object?> items)
        'items': [
          for (final i in items)
            {
              ...i! as Map<String, Object?>,
              'unit_cost': money,
              'line_total': money,
            },
        ],
    };
    return switch (json) {
      {'items': final List<Object?> rows, 'pagination': final page} => {
        'items': [for (final r in rows) purchase(r! as Map<String, Object?>)],
        'pagination': page,
      },
      final Map<String, Object?> p => purchase(p),
      _ => json,
    };
  }

  static ResponseBody _json(int status, Object? data, String message) =>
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
