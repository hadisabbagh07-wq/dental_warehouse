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

  // Laravel invoices (server draft flow, docs/api_contract.md). Never
  // retried automatically except GET.
  static const invoices = '/invoices';
  static const invoice = '/invoices/{id}';
  static const invoiceByNumber = '/invoices/number/{number}';
  static const invoiceDraft = '/invoices/draft';
  static const invoiceItems = '/invoices/{id}/items';
  static const invoiceScan = '/invoices/{id}/scan';
  static const invoiceScanConfirm = '/invoices/{id}/scan/{scan}/confirm';
  static const invoiceItem = '/invoices/draft/{id}/items/{item}';
  static const invoicePrices = '/invoices/{id}/prices';
  static const invoiceFinalize = '/invoices/{id}/finalize';
  static const invoiceCancel = '/invoices/{id}/cancel';
  static const invoiceItemReturn = '/invoices/{id}/items/{item}/return';
  static const invoiceReissue = '/invoices/{id}/reissue';
  static const invoiceReturns = '/invoices/{id}/returns';
  static const invoicePayments = '/invoices/{id}/payments';
  static const invoicePaymentStatus = '/invoices/{id}/payment-status';
  static const customerAccount = '/customers/{id}/account';

  // Catalog. `POST /products` (multipart) is admin only.
  static const products = '/products';
  static const productsSearch = '/products/search';
  static const product = '/products/{id}';

  // Photos of a saved product (admin). `POST /products/{id}` with
  // `_method=PATCH` adds, because a multipart `PATCH` is not read.
  static const productImages = '/products/{id}/images';
  static const productImage = '/products/{id}/images/{imageId}';

  /// A signed stock movement (admin).
  static const productStock = '/products/{id}/stock';
  static const productsIdentify = '/products/identify';

  // Laravel catalog (ADR-0005). `{code}` is URL-encoded by the repo.
  static const productByBarcode = '/products/barcode/{code}';
  static const categories = '/categories';

  /// The units of measure a product's units are made of.
  static const units = '/units';

  // Purchase invoices (stock in), admin only.
  static const purchases = '/purchases';
  static const purchase = '/purchases/{id}';

  // Today's sales on home: an admin sees every seller, a worker their own.
  static const dailySales = '/reports/daily-sales';

  // Exchange rate set by the Super Admin (dashboard).
  static const exchangeRateCurrent = '/exchange-rates/current';

  /// Calls whose 401 is part of the sign-in flow, not an expired session:
  /// a 401 here never ends the session from the interceptor.
  static const Set<String> sessionPaths = {login, logout, me};
}
