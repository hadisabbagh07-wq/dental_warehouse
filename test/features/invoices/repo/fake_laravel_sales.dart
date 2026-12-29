import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dio/dio.dart';

import '../../auth/repo/fake_laravel_auth.dart' show envelope;

/// A stand-in for the Laravel invoice endpoints (docs/api_contract.md):
/// it reads the route and the JSON body like Laravel, lets [server] (the
/// fake) answer, and sends that answer in the envelope with Laravel's
/// status codes. So `SalesRepoImpl` and `FakeSalesRepo` run one contract.
final class FakeLaravelSales implements HttpClientAdapter {
  new(this.server);

  final FakeSalesRepo server;
  bool offline = false;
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
    final body = switch (options.data) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    final q = options.uri.queryParameters;
    int id(String s) => int.parse(s);
    final route = (options.method, options.uri.pathSegments);
    return switch (route) {
      ('POST', ['invoices', 'draft']) => _send(
        201,
        await server.open(
          OpenDraftRequest(
            customerId: body['customer_id'] as int?,
            priceTier: _tier(body['price_tier']),
            notes: body['notes'] as String?,
          ),
        ),
      ),
      ('GET', ['invoices']) => _send(
        200,
        await server.invoices(
          InvoicesQueryRequest(
            status: switch (q['status']) {
              null => null,
              'final' => InvoiceStatus.finalized,
              final s => InvoiceStatus.values.byName(s),
            },
            paymentStatus: q['payment_status'],
            sellerId: int.tryParse(q['seller_id'] ?? ''),
            customerName: q['customer_name'],
            search: q['search'],
            dateFrom: _date(q['date_from']),
            dateTo: _date(q['date_to']),
            page: int.parse(q['page'] ?? '1'),
            perPage: int.parse(q['per_page'] ?? '15'),
          ),
        ),
      ),
      ('GET', ['invoices', 'number', final number]) => _send(
        200,
        await server.byNumber(number),
      ),
      ('GET', ['invoices', final i]) => _send(200, await server.invoice(id(i))),
      ('PATCH', ['invoices', final i]) => _send(
        200,
        await server.update(
          id(i),
          UpdateDraftRequest(
            customerId: body['customer_id'] as int?,
            notes: body['notes'] as String?,
          ),
        ),
      ),
      ('POST', ['invoices', final i, 'items']) => _send(
        201,
        await server.addItem(id(i), switch (body['barcode']) {
          final String code => AddItemRequest.barcode(
            code,
            quantity: body['quantity']! as int,
          ),
          _ => AddItemRequest.product(
            body['product_id']! as int,
            quantity: body['quantity']! as int,
            priceTier: _tier(body['price_tier']),
            productUnitId: body['product_unit_id'] as int?,
          ),
        }),
      ),
      // Multipart, like the app sends it.
      ('POST', ['invoices', final i, 'scan']) => _sendScan(
        await server.scan(id(i), switch (options.data) {
          final FormData form =>
            form.fields.firstWhere((f) => f.key == 'barcode').value,
          _ => throw StateError('a scan is multipart'),
        }),
      ),
      ('POST', ['invoices', final i, 'scan', final scan, 'confirm']) => _send(
        200,
        await server.confirmScan(
          id(i),
          id(scan),
          ConfirmScanRequest(
            productId: body['product_id']! as int,
            quantity: body['quantity']! as int,
            priceTier: _tier(body['price_tier'])!,
            productUnitId: body['product_unit_id'] as int?,
          ),
        ),
      ),
      ('PATCH', ['invoices', 'draft', final i, 'items', final item]) => _send(
        200,
        switch (body['price_tier']) {
          // One line switched to its other price.
          final String tier => await server.changeLineTier(
            id(i),
            id(item),
            PriceTier.values.byName(tier),
            productUnitId: body['product_unit_id'] as int?,
          ),
          _ when body['product_unit_id'] != null => await server.changeLineUnit(
            id(i),
            id(item),
            body['product_unit_id']! as int,
          ),
          _ => await server.changeQuantity(
            id(i),
            id(item),
            body['quantity']! as int,
          ),
        },
      ),
      ('DELETE', ['invoices', 'draft', final i, 'items', final item]) => _send(
        200,
        await server.removeItem(id(i), id(item)),
      ),
      ('PUT', ['invoices', final i, 'prices']) => _send(
        200,
        await server.editPrices(id(i), _prices(body)),
      ),
      ('POST', ['invoices', final i, 'finalize']) => _send(
        200,
        await server.finalize(id(i), _finalize(body)),
      ),
      ('POST', ['invoices', final i, 'cancel']) => _send(
        200,
        await server.cancel(id(i), reason: body['reason'] as String?),
      ),
      ('POST', ['invoices', final i, 'items', final item, 'return']) => _send(
        201,
        await server.returnItem(
          id(i),
          id(item),
          quantity: body['quantity'] as int?,
        ),
      ),
      ('POST', ['invoices', final i, 'reissue']) => _send(
        201,
        await server.reissue(
          id(i),
          ReissueRequest(
            settlement: body['settlement'] == 'refund'
                ? ReturnSettlement.refund
                : ReturnSettlement.storeCredit,
            refundCurrency: _currency(body['refund_currency']),
            refundMethod: _method(body['refund_method']),
            reason: body['reason'] as String?,
          ),
        ),
      ),
      ('GET', ['invoices', final i, 'returns']) => _send(
        200,
        await server.returnsOf(id(i)),
      ),
      ('POST', ['invoices', final i, 'payments']) => _send(
        201,
        await server.pay(id(i), _pay(body)),
      ),
      ('PATCH', ['invoices', final i, 'payment-status']) => _send(
        200,
        await server.changePaymentStatus(id(i), _status(body)),
      ),
      ('GET', ['customers', final c, 'account']) => _send(
        200,
        await server.account(CustomerId(id(c))),
      ),
      _ => _json(404, {'error_code': 'not_found'}, 'Not found'),
    };
  }

  static DateTime? _date(String? v) => v == null ? null : DateTime.parse(v);

  static PriceTier? _tier(Object? v) =>
      v == null ? null : PriceTier.values.byName(v as String);

  static MoneyCurrency? _currency(Object? v) =>
      v == null ? null : MoneyCurrency.values.byName(v as String);

  static PaymentMethod? _method(Object? v) => switch (v) {
    'cash' => PaymentMethod.cash,
    'card' => PaymentMethod.card,
    'bank_transfer' => PaymentMethod.bankTransfer,
    _ => null,
  };

  static MoneyValue _amount(Object? v, MoneyCurrency c) =>
      MoneyValue.parse(v, c == MoneyCurrency.usd ? Currency.usd : Currency.syp);

  static EditPricesRequest _prices(Map<String, Object?> body) {
    final currency = _currency(body['currency'])!;
    return EditPricesRequest(
      currency: currency,
      items: [
        for (final item
            in (body['items']! as List<Object?>).cast<Map<String, Object?>>())
          EditedPriceRequest(
            id: item['id']! as int,
            adjustedUnitPrice: _amount(item['adjusted_unit_price'], currency),
          ),
      ],
    );
  }

  static FinalizeRequest _finalize(Map<String, Object?> body) {
    // CLAUDE.md §1: the app never sends a partial payment.
    if (body.containsKey('paid_amount') || body['payment_mode'] == 'partial') {
      throw StateError('finalize sent a partial payment: $body');
    }
    final currency = _currency(body['payment_currency'])!;
    return FinalizeRequest(
      paymentMode: PaymentMode.values.byName(body['payment_mode']! as String),
      paymentCurrency: currency,
      paymentMethod: _method(body['payment_method']) ?? PaymentMethod.cash,
      dueDate: _date(body['due_date'] as String?),
    );
  }

  static PayInvoiceRequest _pay(Map<String, Object?> body) {
    final currency = _currency(body['currency'])!;
    return PayInvoiceRequest(
      amount: _amount(body['amount'], currency),
      currency: currency,
      method: _method(body['method']) ?? PaymentMethod.cash,
    );
  }

  static PaymentStatusRequest _status(Map<String, Object?> body) =>
      switch (body['payment_status']) {
        'paid' => PaymentStatusRequest.paid(
          currency: _currency(body['currency'])!,
          method: _method(body['method'])!,
          note: body['note'] as String?,
        ),
        'unpaid' => PaymentStatusRequest.unpaid(
          reason: body['reason'] as String?,
        ),
        final other => throw StateError('payment_status $other'),
      };

  static ResponseBody _sendScan(ApiResult<SaleScanModel> result) =>
      switch (result) {
        Success(:final data) => _json(201, {
          'scan_id': data.scanId,
          'result': switch (data.result) {
            SaleScanResult.autoAdded => 'auto_added',
            SaleScanResult.needsConfirmation => 'needs_confirmation',
          },
          'method': 'barcode',
          'quantity': 1,
          'candidates': [
            for (final c in data.candidates) {'product_id': c.productId},
          ],
          'invoice': data.invoice.toJson(),
        }, 'تم بنجاح.'),
        Failure() => _send(201, result),
      };

  static ResponseBody _send(int status, ApiResult<Object?> result) =>
      switch (result) {
        Success(:final data) => _json(status, _toJson(data), 'تم بنجاح.'),
        Failure(:final error) => _json(error.statusCode ?? 500, {
          'error_code': error.code,
          if (error.fieldErrors.isNotEmpty) 'errors': error.fieldErrors,
        }, error.message ?? ''),
      };

  static Object? _toJson(Object? data) => switch (data) {
    final List<Object?> list => [for (final e in list) _toJson(e)],
    final PageData<Object?> page => {
      'items': _toJson(page.items),
      'pagination': {
        'current_page': page.pagination.currentPage,
        'last_page': page.pagination.lastPage,
        'per_page': page.pagination.perPage,
        'total': page.pagination.total,
      },
    },
    null => null,
    _ => (data as dynamic).toJson(),
  };

  static ResponseBody _json(int status, Object? data, String message) =>
      ResponseBody.fromString(
        jsonEncode(envelope(status, data, message: message)),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
