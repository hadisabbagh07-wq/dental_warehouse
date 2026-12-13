/// Every API path, in one place. Documented in docs/api_contract.md.
///
/// The host comes from `--dart-define=API_BASE_URL=...` (never hardcoded);
/// `AppConfig` validates it at start-up. Paths are relative to the host,
/// which already ends in the API prefix (for example `https://x.com/api`).
abstract final class EndPoints {
  static const host = String.fromEnvironment('API_BASE_URL');

  // Auth (Sanctum tokens).
  static const login = '/auth/login';
  static const me = '/auth/me';
  static const logout = '/auth/logout';

  // Customers. `{id}` is filled in by Retrofit's @Path.
  static const customers = '/customers';
  static const customer = '/customers/{id}';
  static const customerCreditStatus = '/customers/{id}/credit-status';

  // Laravel invoices (server draft flow, docs/api_contract.md). Never
  // retried automatically except GET.
  static const invoices = '/invoices';
  static const invoice = '/invoices/{id}';
  static const invoiceByNumber = '/invoices/number/{number}';
  static const invoiceDraft = '/invoices/draft';
  static const invoiceItems = '/invoices/{id}/items';
  static const invoiceItem = '/invoices/{id}/items/{item}';
  static const invoicePrices = '/invoices/{id}/prices';
  static const invoiceFinalize = '/invoices/{id}/finalize';
  static const invoiceCancel = '/invoices/{id}/cancel';
  static const invoiceItemReturn = '/invoices/{id}/items/{item}/return';
  static const invoiceReissue = '/invoices/{id}/reissue';
  static const invoiceReturns = '/invoices/{id}/returns';
  static const invoicePayments = '/invoices/{id}/payments';
  static const customerAccount = '/customers/{id}/account';

  // Sales invoices. Every POST carries an `Idempotency-Key` header.
  static const salesInvoices = '/sales-invoices';
  static const salesInvoice = '/sales-invoices/{id}';
  static const salesInvoiceReturns = '/sales-invoices/{id}/returns';
  static const salesInvoiceCorrections =
      '/sales-invoices/{id}/payment-corrections';
  static const salesInvoiceAudit = '/sales-invoices/{id}/audit';

  // Catalog (read-only in this phase).
  static const products = '/products';
  static const product = '/products/{id}';
  static const productByCode = '/products/by-code';
  static const productsIdentify = '/products/identify';
  static const catalogFilters = '/catalog/filters';

  // Laravel catalog (ADR-0005). `{code}` is URL-encoded by the repo.
  static const productByBarcode = '/products/barcode/{code}';
  static const categories = '/categories';

  // Exchange rate set by the Super Admin.
  static const exchangeRate = '/exchange-rate';

  /// Calls whose 401 is part of the sign-in flow, not an expired session:
  /// a 401 here never ends the session from the interceptor.
  static const Set<String> sessionPaths = {login, logout, me};
}
