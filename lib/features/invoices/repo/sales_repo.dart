import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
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
/// `invoice_empty`, `forbidden` (workers on [editPrices], and on another
/// worker's draft).
abstract interface class SaleDraftRepo {
  Future<ApiResult<InvoiceModel>> open(OpenDraftRequest request);

  /// The draft kept on the device (by its id), as the server has it now.
  Future<ApiResult<InvoiceModel>> draft(int id);

  /// The sale [sellerId] left unfinished, with its lines; null when there is
  /// none. One with products comes before an empty one, then the newest.
  Future<ApiResult<InvoiceModel?>> openDraft(int sellerId);

  Future<ApiResult<InvoiceModel>> addItem(int id, AddItemRequest request);

  /// Adds one of the product with this [barcode] (`POST /invoices/{id}/scan`).
  /// A line already on the draft keeps its price. Only barcodes are known
  /// here, not product codes: `product_not_found`.
  Future<ApiResult<SaleScanModel>> scan(int id, String barcode);

  /// The product the seller picked after a scan that needed confirmation.
  /// `scan_already_handled` when it was confirmed before.
  Future<ApiResult<InvoiceModel>> confirmScan(
    int id,
    int scanId,
    ConfirmScanRequest request,
  );

  Future<ApiResult<InvoiceModel>> changeQuantity(
    int id,
    int itemId,
    int quantity,
  );

  /// Sells one line at its other price:
  /// `PATCH /invoices/draft/{id}/items/{item} {price_tier}`. An edited price is
  /// replaced by the new list price. `unit_changed` when the line's unit was
  /// edited since it was added: [productUnitId] then goes along, and the
  /// line takes the unit as it is now.
  Future<ApiResult<InvoiceModel>> changeLineTier(
    int id,
    int itemId,
    PriceTier tier, {
    int? productUnitId,
  });

  /// Sells one line in another unit of its product
  /// (`{product_unit_id}`, `units[].id`), at that unit's list price.
  /// `unit_already_in_invoice` when that unit has its own line,
  /// `unit_draft_only` on a final invoice.
  Future<ApiResult<InvoiceModel>> changeLineUnit(
    int id,
    int itemId,
    int productUnitId,
  );

  /// The quantity goes back to stock.
  Future<ApiResult<InvoiceModel>> removeItem(int id, int itemId);

  /// Customer and notes. Never changes a price.
  Future<ApiResult<InvoiceModel>> update(int id, UpdateDraftRequest request);

  Future<ApiResult<InvoiceModel>> editPrices(int id, EditPricesRequest request);

  Future<ApiResult<InvoiceModel>> finalize(int id, FinalizeRequest request);

  /// The seller's own draft (an admin: any draft). [reason] is optional.
  Future<ApiResult<InvoiceModel>> cancel(int id, {String? reason});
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
/// Errors: `validation_failed` (field `amount`) when paying more than due;
/// `forbidden` for workers.
abstract interface class DebtsRepo {
  Future<ApiResult<PaymentModel>> pay(int invoiceId, PayInvoiceRequest request);

  /// "مدفوعة" or "دين" on a final invoice (`PATCH
  /// /invoices/{id}/payment-status`), answered with the whole invoice.
  /// `validation_failed` when it is already paid (or unpaid), or when a
  /// payment is shared with other invoices: the app shows the message.
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  );

  Future<ApiResult<CustomerAccountModel>> account(CustomerId customer);
}
