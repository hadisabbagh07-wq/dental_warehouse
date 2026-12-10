import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_audit_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';

export 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
export 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart'
    show ReturnErrorCodes;

/// Saves a sales invoice (`createSalesInvoice`). CLAUDE.md v2 section 4:
/// creating and reading invoices are separate interfaces ([InvoiceReader]).
///
/// Two implementations honor the same contract (shared tests):
/// `InvoicesRepoImpl` (Retrofit) and `FakeInvoicesRepo` (in memory).
/// Never throws.
abstract interface class InvoiceCreator {
  /// [idempotencyKey] is generated once per draft and sent with every
  /// attempt: the same key always yields the same invoice, never a second
  /// one. A refusal is a [Failure]; read it with `SaleRejectionModel.of`
  /// (`rate_changed`, `insufficient_stock`, `below_cost`,
  /// `customer_required`, `paid_invalid`).
  Future<ApiResult<SaleInvoiceModel>> createSale(
    NewSaleModel sale, {
    required String idempotencyKey,
  });
}

/// The customer's room under their credit limit, for the warning in the
/// payment sheet (D2). Every role that sells; the limit itself only with
/// `viewDebts`.
abstract interface class CustomerCreditRepo {
  /// [ApiErrorType.notFound] when the customer does not exist.
  Future<ApiResult<CreditStatusModel>> creditStatus(
    CustomerId id,
    Currency currency,
  );
}

/// Lists and opens saved sales (`createSalesInvoice`). D8: a day by
/// default, a search by number or customer across every date.
abstract interface class InvoiceReader {
  Future<ApiResult<InvoicePageModel>> list(InvoiceListQueryModel query);

  /// [ApiErrorType.notFound] when the invoice does not exist.
  Future<ApiResult<InvoiceDetailsModel>> details(SaleInvoiceId id);
}

/// Returns goods from a saved sale (`createReturn`). The return is its own
/// document; the invoice is never edited.
abstract interface class ReturnCreator {
  /// [idempotencyKey]: one per return screen, so a retry never returns
  /// twice. A refusal is 422 `invalid_return` with field codes
  /// `lines.N.quantity` = `over_return` or `lines` = `nothing_picked`.
  Future<ApiResult<SaleReturnModel>> createReturn(
    SaleInvoiceId invoice,
    List<ReturnPick> picks, {
    required String idempotencyKey,
  });
}

/// Corrects how a saved sale was paid, with a reason (`correctPayment`,
/// Admin). The server keeps the correction as an audited record.
abstract interface class PaymentCorrector {
  /// The invoice as it stands after the correction. 422 with
  /// `reason_required`, `has_returns`, `unchanged`, `customer_required`
  /// or `paid_invalid`; 403 without the permission.
  Future<ApiResult<InvoiceDetailsModel>> correctPayment(
    SaleInvoiceId invoice,
    PaymentPlan payment, {
    required String reason,
    required String idempotencyKey,
  });
}

/// The audit history of an invoice's corrections (`correctPayment`).
abstract interface class InvoiceAuditReader {
  Future<ApiResult<List<InvoiceAuditEntryModel>>> audit(SaleInvoiceId invoice);
}
