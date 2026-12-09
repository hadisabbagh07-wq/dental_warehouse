import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';

export 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';

/// Saves a sales invoice (`createSalesInvoice`). CLAUDE.md v2 section 4:
/// creating and reading invoices are separate interfaces; the reader comes
/// with Phase 4b.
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
