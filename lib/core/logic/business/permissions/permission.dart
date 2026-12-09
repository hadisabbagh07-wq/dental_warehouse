/// Capabilities the server grants to a user.
///
/// The server is the authority (CLAUDE.md section 1). The app reads the
/// user's permissions from the login response and only hides what the user
/// cannot do; it never relies on hiding as security. Widgets check a
/// permission, never a role.
enum Permission {
  viewWholesalePrice,
  manageProducts,
  createSalesInvoice,
  createPurchaseInvoice,

  /// List, search, add and edit a customer's basic data. Every role.
  manageCustomers,

  /// Set or change a customer's credit limit. Admin.
  editCreditLimit,

  /// See debt details and payment history. Admin.
  viewDebts,

  /// Delete a customer. Admin.
  deleteCustomer,
  recordPayment,
  sellBelowCost,
}

/// Reads the signed-in user's permissions. Fake repos use it to answer
/// like the server, which decides from the token.
typedef PermissionsLookup = Future<Set<Permission>> Function();
