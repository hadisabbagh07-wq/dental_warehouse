import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_read_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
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
  bool offline = false;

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
              'per_page': server.pageSize,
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
