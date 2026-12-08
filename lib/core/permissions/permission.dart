/// Capabilities the server grants to a user.
///
/// The server is the authority (CLAUDE.md section 1). The app reads the
/// user's permissions from the login response and only hides what the user
/// cannot do; it never relies on hiding as security.
enum Permission {
  viewWholesalePrice,
  manageProducts,
  createSalesInvoice,
  createPurchaseInvoice,
  manageCustomers,
  recordPayment,
  sellBelowCost,
}
