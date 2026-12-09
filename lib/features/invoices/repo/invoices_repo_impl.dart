import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_audit_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_read_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoice_actions_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_invoice_request.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/web_services/invoices_web_services.dart';

/// Every invoices interface over the Laravel endpoints in
/// docs/api_contract.md.
final class InvoicesRepoImpl
    implements
        InvoiceCreator,
        CustomerCreditRepo,
        InvoiceReader,
        ReturnCreator,
        PaymentCorrector,
        InvoiceAuditReader {
  new(this._api);

  final InvoicesWebServices _api;

  @override
  Future<ApiResult<SaleInvoiceModel>> createSale(
    NewSaleModel sale, {
    required String idempotencyKey,
  }) => ErrorHandler.guard(
    () async => (await _api.createSale(
      idempotencyKey,
      SaleInvoiceRequest.fromSale(sale),
    )).data.toInvoice(),
  );

  @override
  Future<ApiResult<CreditStatusModel>> creditStatus(
    CustomerId id,
    Currency currency,
  ) => ErrorHandler.guard(
    () async =>
        (await _api.creditStatus(id.value, currency.code)).toStatus(currency),
  );

  @override
  Future<ApiResult<InvoicePageModel>> list(InvoiceListQueryModel query) =>
      ErrorHandler.guard(() async {
        final text = query.text.trim();
        return (await _api.list(
          date: query.searchesAllDates ? null : wireDate(query.day),
          q: text.isEmpty ? null : text,
          types: query.types.isEmpty
              ? null
              : [for (final t in query.types) t.name],
          statuses: [
            for (final s in query.statuses)
              if (s != ReturnStatus.none) returnStatusToWire(s),
          ].nullIfEmpty,
          page: query.page < 1 ? 1 : query.page,
        )).toPage();
      });

  @override
  Future<ApiResult<InvoiceDetailsModel>> details(SaleInvoiceId id) =>
      ErrorHandler.guard(
        () async => (await _api.details(id.value)).data.toDetails(),
      );

  @override
  Future<ApiResult<SaleReturnModel>> createReturn(
    SaleInvoiceId invoice,
    List<ReturnPick> picks, {
    required String idempotencyKey,
  }) => ErrorHandler.guard(
    () async => (await _api.createReturn(
      invoice.value,
      idempotencyKey,
      SaleReturnRequest.fromPicks(picks),
    )).toReturn(),
  );

  @override
  Future<ApiResult<InvoiceDetailsModel>> correctPayment(
    SaleInvoiceId invoice,
    PaymentPlan payment, {
    required String reason,
    required String idempotencyKey,
  }) => ErrorHandler.guard(
    () async => (await _api.correctPayment(
      invoice.value,
      idempotencyKey,
      PaymentCorrectionRequest.fromPlan(payment, reason),
    )).data.toDetails(),
  );

  @override
  Future<ApiResult<List<InvoiceAuditEntryModel>>> audit(
    SaleInvoiceId invoice,
  ) => ErrorHandler.guard(
    () async => (await _api.audit(invoice.value)).toEntries(),
  );
}

/// `YYYY-MM-DD` of [day] as the device sees it.
String wireDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

extension on List<String> {
  List<String>? get nullIfEmpty => isEmpty ? null : this;
}
