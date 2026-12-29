/// The `data.error_code` values of the Laravel API (docs/api_contract.md),
/// plus the app's own codes. Code compares an error code with these,
/// never message text (see `ApiError.code`).
abstract final class ApiCodes {
  static const validationFailed = 'validation_failed';
  static const invalidCredentials = 'invalid_credentials';
  static const unauthenticated = 'unauthenticated';
  static const accountDisabled = 'account_disabled';
  static const forbidden = 'forbidden';
  static const invoiceEditForbidden = 'invoice_edit_forbidden';
  static const notFound = 'not_found';
  static const productNotFound = 'product_not_found';
  static const draftNotFound = 'draft_not_found';

  /// A scan that was already confirmed.
  static const scanAlreadyHandled = 'scan_already_handled';
  static const insufficientStock = 'insufficient_stock';

  /// A line's unit: only a draft's may change; the product already has a
  /// line in that unit; the product's units were edited meanwhile.
  static const unitDraftOnly = 'unit_draft_only';
  static const unitAlreadyInInvoice = 'unit_already_in_invoice';
  static const unitChanged = 'unit_changed';

  /// The base unit of a product that has stock movements cannot change.
  static const baseUnitLocked = 'base_unit_locked';
  static const belowCost = 'below_cost';

  /// Under the lowest price the product's maximum discount allows.
  static const belowMinPrice = 'below_min_price';
  static const priceMissing = 'price_missing';
  static const customerRequired = 'customer_required';
  static const invoiceEmpty = 'invoice_empty';
  static const invoiceHasPayments = 'invoice_has_payments';
  static const priceTierDraftOnly = 'price_tier_draft_only';
  static const invoiceReplaced = 'invoice_replaced';
  static const returnQuantityExceeded = 'return_quantity_exceeded';
  static const amountExceedsDue = 'amount_exceeds_due';
  static const alreadyPaid = 'already_paid';
  static const returnWindowClosed = 'return_window_closed';
  static const tooManyRequests = 'too_many_requests';
  static const serviceBusy = 'service_busy';
  static const serverError = 'server_error';

  /// App code: a `super_admin` signed in; that account uses the dashboard.
  static const dashboardOnly = 'dashboard_only';

  /// App code: `insufficient_stock` on a product with nothing left at all.
  static const soldOut = 'sold_out';

  /// Local: a scanned code that cannot be a product code (blank).
  static const misreadCode = 'misread_code';
}
