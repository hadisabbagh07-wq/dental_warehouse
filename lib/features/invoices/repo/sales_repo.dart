import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';

// Laravel invoices (docs/api_contract.md, ADR-0005), split by capability.
// The server computes and rounds every amount: each method returns what
// the server sent. None of these is retried automatically except reads.

/// The sale as a server draft. Every step answers with the whole draft.
///
/// Errors (`ApiError.code`): `insufficient_stock` (field `quantity`),
/// `below_cost`, `draft_not_found`, `customer_required`, `product_not_found`,
/// `forbidden` (workers on [editPrices] and [cancel] today).
abstract interface class SaleDraftRepo {
  Future<ApiResult<InvoiceModel>> open(OpenDraftRequest request);

  /// The draft kept on the device (by its id), as the server has it now.
  Future<ApiResult<InvoiceModel>> draft(int id);

  Future<ApiResult<InvoiceModel>> addItem(int id, AddItemRequest request);

  Future<ApiResult<InvoiceModel>> changeQuantity(
    int id,
    int itemId,
    int quantity,
  );

  /// Sells one line at its other price (target contract, not in v12 yet):
  /// `PATCH /invoices/{id}/items/{item} {price_tier}`. An edited price is
  /// replaced by the new list price.
  Future<ApiResult<InvoiceModel>> changeLineTier(
    int id,
    int itemId,
    PriceTier tier,
  );

  /// The quantity goes back to stock.
  Future<ApiResult<InvoiceModel>> removeItem(int id, int itemId);

  /// Customer and notes. A new customer re-prices the lines still on
  /// their default list price (target contract).
  Future<ApiResult<InvoiceModel>> update(int id, UpdateDraftRequest request);

  Future<ApiResult<InvoiceModel>> editPrices(int id, EditPricesRequest request);

  Future<ApiResult<InvoiceModel>> finalize(int id, FinalizeRequest request);

  Future<ApiResult<InvoiceModel>> cancel(int id);
}

/// Reading invoices. Workers get only their own: another worker's invoice
/// is `403 forbidden`; an unknown number is `404 not_found`.
abstract interface class InvoiceReader {
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  );

  Future<ApiResult<InvoiceModel>> invoice(int id);

  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber);
}

/// Returns: tap items, then reissue with a settlement.
///
/// Errors: `forbidden` (workers on [returnItem] today),
/// `return_window_closed`, `validation_failed` (reissuing a replaced
/// invoice: field `invoice`).
abstract interface class ReturnsRepo {
  /// Returns [quantity] of the line (all that is left when `null`).
  Future<ApiResult<ReturnTapModel>> returnItem(
    int invoiceId,
    int itemId, {
    int? quantity,
  });

  /// The new invoice (the old one becomes `replaced`).
  Future<ApiResult<InvoiceModel>> reissue(
    int invoiceId,
    ReissueRequest request,
  );

  /// With their settlement (debt reduced, store credit, refund).
  Future<ApiResult<List<ReturnModel>>> returnsOf(int invoiceId);
}

/// Debts: "تسديد دين" pays one invoice (it keeps its number); the
/// customer account is Admin-only.
///
/// Errors: `validation_failed` (field `amount`) when paying more than due.
abstract interface class DebtsRepo {
  Future<ApiResult<PaymentModel>> pay(int invoiceId, PayInvoiceRequest request);

  Future<ApiResult<CustomerAccountModel>> account(CustomerId customer);
}

/// Payment status (admin, final invoices): "مدفوعة" records one payment
/// for everything still due; "دين" voids this invoice's payments.
///
/// Errors: `forbidden` (workers), `validation_failed` (already paid, a
/// payment shared with other invoices or one that left credit: the app
/// shows the server's message as is).
abstract interface class PaymentStatusRepo {
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  );
}
