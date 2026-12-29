/// What a signed-in user may do in the app.
///
/// Derived from the role in one place (`role_permissions.dart`); the server
/// sends only the role and stays the authority. Widgets and route guards
/// check a permission, never a role.
enum Permission {
  /// Open a draft, add items, change quantities, switch a line's price
  /// and finalize it (full or debt). Every role.
  createSalesInvoice,

  /// List, search and add customers. Every role.
  manageCustomers,

  /// Change a customer's data. Admin.
  editCustomer,

  /// Delete a customer. Admin.
  deleteCustomer,

  /// A customer's account: balance and open invoices. Admin.
  viewDebts,

  /// Change a line's unit price on a draft (25% warning). Admin.
  editPrices,

  /// Cancel their own draft ("فاتورة جديدة" cancels the open one). Every
  /// role, drafts only: nobody cancels a final invoice in the app.
  cancelDraft,

  /// Return items from a final invoice and reissue it. Admin.
  createReturn,

  /// "تسديد دين": pay an invoice. Admin.
  recordPayment,

  /// Mark a final invoice paid or unpaid. Admin.
  changePaymentStatus,

  /// Add a product. Admin.
  addProduct,

  /// Add, order and delete the photos of a saved product. Admin.
  editProductPhotos,

  /// Set or remove the barcode of a product or of one of its units. Admin.
  editProductBarcode,

  /// Define the packaging units of a saved product. Admin.
  editProductUnits,

  /// Set what is printed on a product's box, for recognition by photo.
  /// Admin.
  editRecognitionTexts,

  /// Correct a product's stock to a counted quantity. Admin.
  adjustStock,

  /// Record and read purchases. Admin.
  managePurchases,

  /// See every seller's invoices (the server sends a worker only their
  /// own). Admin.
  viewAllInvoices,

  /// Choose the printer of this device and print a test page. Every role.
  connectPrinter,

  /// Change the paper width and the cash drawer of this device. Admin; a
  /// worker sees both read-only.
  managePrinter,
}

/// Reads the signed-in user's permissions. Fake repos use it to answer
/// like the server, which decides from the token.
typedef PermissionsLookup = Future<Set<Permission>> Function();
