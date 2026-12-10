import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_read_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dio/dio.dart';

/// A stand-in for the Laravel sales-invoice endpoints
/// (docs/api_contract.md). It reads the wire format by hand (not with the
/// app's request classes), lets [FakeInvoicesRepo] decide like the server,
/// and writes the answer back as JSON, so `InvoicesRepoImpl` is tested
/// over the real wire.
final class FakeLaravelInvoices implements HttpClientAdapter {
  new(this.server);

  final FakeInvoicesRepo server;
  final List<RequestOptions> requests = [];
  final Set<String> _keysSeen = {};
  bool offline = false;

  /// Saves the sale, then loses the answer once (a receive timeout), as a
  /// flaky network would after the server committed.
  bool dropNextAnswer = false;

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
    final segments = Uri.parse(options.path).pathSegments;
    switch ((options.method, segments)) {
      case ('POST', ['sales-invoices']):
        final key = options.headers['Idempotency-Key'] as String?;
        if (key == null || key.isEmpty) return _json(400, {'message': 'key'});
        final result = await server.createSale(
          _readSale(options.data! as Map<String, Object?>),
          idempotencyKey: key,
        );
        if (dropNextAnswer && result.isSuccess) {
          dropNextAnswer = false;
          _keysSeen.add(key);
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          );
        }
        return switch (result) {
          Success(:final data) => _json(_keysSeen.add(key) ? 201 : 200, {
            'data': SaleInvoiceResponseModel.fromInvoice(data).toJson(),
          }),
          Failure(:final error) => _error(error),
        };
      case ('GET', ['customers', final id, 'credit-status']):
        final currency = Currency.values.firstWhere(
          (c) => c.code == options.queryParameters['currency'],
        );
        final result = await server.creditStatus(
          CustomerId(int.parse(id)),
          currency,
        );
        return switch (result) {
          Success(:final data) => _json(
            200,
            CreditStatusResponseModel.fromStatus(data, currency).toJson(),
          ),
          Failure(:final error) => _error(error),
        };
      case ('GET', ['sales-invoices']):
        final q = options.queryParameters;
        final date = q['date'] as String?;
        final text = q['q'] as String? ?? '';
        if (date == null && text.isEmpty) return _json(422, const {});
        final result = await server.list(
          InvoiceListQueryModel(
            day: date == null ? DateTime(2000) : DateTime.parse(date),
            text: text,
            page: q['page'] as int? ?? 1,
            types: {
              for (final t in q['type[]'] as List<Object?>? ?? const [])
                PaymentType.values.byName(t! as String),
            },
            statuses: {
              for (final t in q['status[]'] as List<Object?>? ?? const [])
                returnStatusFromWire(t! as String)!,
            },
          ),
        );
        return switch (result) {
          Success(:final data) => _json(200, {
            'data': [
              for (final i in data.invoices)
                InvoiceSummaryResponseModel.fromSummary(i).toJson(),
            ],
            'meta': {
              'current_page': data.page,
              'last_page': data.hasMore ? data.page + 1 : data.page,
              'per_page': FakeInvoicesRepo.pageSize,
              'total': data.invoices.length,
            },
          }),
          Failure(:final error) => _error(error),
        };
      case ('GET', ['sales-invoices', final id]):
        return _details(await server.details(SaleInvoiceId(int.parse(id))));
      case ('POST', ['sales-invoices', final id, 'returns']):
        final key = options.headers['Idempotency-Key'] as String?;
        if (key == null || key.isEmpty) return _json(400, {'message': 'key'});
        final invoice = SaleInvoiceId(int.parse(id));
        final body = options.data! as Map<String, Object?>;
        final result = await server.createReturn(invoice, [
          for (final raw in body['lines']! as List<Object?>)
            if (raw case final Map<String, Object?> l)
              (lineId: l['line_id']! as int, quantity: l['quantity']! as int),
        ], idempotencyKey: key);
        return switch (result) {
          Success(:final data) => _json(201, {
            'data': SaleReturnResponseModel.fromReturn(data).toJson(),
            'currency': data.amount.currency.code,
          }),
          Failure(:final error) => _error(error),
        };
      case ('POST', ['sales-invoices', final id, 'payment-corrections']):
        final key = options.headers['Idempotency-Key'] as String?;
        if (key == null || key.isEmpty) return _json(400, {'message': 'key'});
        final invoice = SaleInvoiceId(int.parse(id));
        final body = options.data! as Map<String, Object?>;
        final payment = body['payment']! as Map<String, Object?>;
        final current = (await server.details(invoice)).dataOrNull;
        final currency = current?.invoice.currency ?? Currency.syp;
        return _details(
          await server.correctPayment(
            invoice,
            switch (payment['type']) {
              'cash' => const PaymentPlan.cash(),
              'credit' => const PaymentPlan.credit(),
              _ => PaymentPlan.partial(
                Money(payment['paid_minor']! as int, currency),
              ),
            },
            reason: body['reason']! as String,
            idempotencyKey: key,
          ),
        );
      case ('GET', ['sales-invoices', final id, 'audit']):
        final invoice = SaleInvoiceId(int.parse(id));
        final result = await server.audit(invoice);
        final currency = (await server.details(invoice))
            .dataOrNull
            ?.invoice
            .currency;
        return switch (result) {
          Success(:final data) => _json(
            200,
            InvoiceAuditPageResponseModel(
              currency: currency!.code,
              data: [
                for (final e in data) InvoiceAuditResponseModel.fromEntry(e),
              ],
            ).toJson(),
          ),
          Failure(:final error) => _error(error),
        };
      default:
        return _json(404, const {});
    }
  }

  static ResponseBody _details(ApiResult<InvoiceDetailsModel> result) =>
      switch (result) {
        Success(:final data) => _json(200, {
          'data': InvoiceDetailsResponseModel.fromDetails(data).toJson(),
        }),
        Failure(:final error) => _error(error),
      };

  static NewSaleModel _readSale(Map<String, Object?> body) {
    final currency = Currency.values.firstWhere(
      (c) => c.code == body['currency'],
    );
    Money money(Object? minor) => Money(minor! as int, currency);
    final payment = body['payment']! as Map<String, Object?>;
    return NewSaleModel(
      currency: currency,
      tier: PriceTier.values.byName(body['price_tier']! as String),
      rate: ExchangeRate(body['exchange_rate']! as int),
      customerId: switch (body['customer_id']) {
        final int id => CustomerId(id),
        _ => null,
      },
      payment: switch (payment['type']) {
        'cash' => const PaymentPlan.cash(),
        'credit' => const PaymentPlan.credit(),
        _ => PaymentPlan.partial(money(payment['paid_minor'])),
      },
      lines: [
        for (final raw in body['lines']! as List<Object?>)
          if (raw case final Map<String, Object?> l)
            NewSaleLineModel(
              productId: ProductId(l['product_id']! as int),
              quantity: l['quantity']! as int,
              unitPrice: money(l['unit_price_minor']),
              basePrice: money(l['base_price_minor']),
            ),
      ],
    );
  }

  static ResponseBody _error(ApiError e) => _json(e.statusCode ?? 500, {
    'message': ?e.message,
    'code': ?e.code,
    if (e.fieldErrors.isNotEmpty) 'errors': e.fieldErrors,
    if (e.fieldCodes.isNotEmpty) 'error_codes': e.fieldCodes,
  });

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
