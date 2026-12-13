import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';

/// Every route path and name in the app, in one place. Navigate by name
/// (`context.goNamed` / `pushNamed`); paths are for the router and the
/// redirect rules.
abstract final class Routes {
  static const home = '/';
  static const products = '/products';

  /// Inside the Products tab: back returns to the catalog as it was.
  static const productDetails = '/products/:id';
  static const invoices = '/invoices';
  static const customers = '/customers';
  static const customerNew = '/customers/new';
  static const customerDetails = '/customers/:id';
  static const customerEdit = '/customers/:id/edit';
  static const settings = '/settings';
  static const newSale = '/invoices/new';

  /// Right after a save; the invoice travels as `extra`.
  static const saleReceipt = '/invoices/:id/receipt';

  /// A saved invoice, over the shell (the list keeps its place). Declared
  /// after [newSale] so `new` is never read as an id.
  static const invoiceDetails = '/invoices/:id';
  static const invoiceReturn = '/invoices/:id/return';
  static const invoiceCorrection = '/invoices/:id/correct';
  static const invoiceAudit = '/invoices/:id/audit';

  /// Right after a return is saved; the return travels as `extra`.
  static const returnReceipt = '/invoices/:id/return/receipt';
  static const newPurchase = '/purchases/new';

  /// The barcode scanner, over everything. A `ScanRequestModel` travels
  /// as `extra`; it closes with a `ScanOutcomeModel`.
  static const scan = '/scan';

  /// Recognize a product from a photo, opened from the scanner. A
  /// `ScanRequestModel` travels as `extra`; it closes with a
  /// `PhotoOutcomeModel`.
  static const scanPhoto = '/scan/photo';
  static const splash = '/splash';
  static const login = '/login';

  /// Dev builds only.
  static const gallery = '/gallery';

  // Route names.
  static const homeName = 'home';
  static const productsName = 'products';
  static const productDetailsName = 'productDetails';
  static const invoicesName = 'invoices';
  static const customersName = 'customers';
  static const customerNewName = 'customerNew';
  static const customerDetailsName = 'customerDetails';
  static const customerEditName = 'customerEdit';
  static const settingsName = 'settings';
  static const newSaleName = 'newSale';
  static const saleReceiptName = 'saleReceipt';
  static const invoiceDetailsName = 'invoiceDetails';
  static const invoiceReturnName = 'invoiceReturn';
  static const invoiceCorrectionName = 'invoiceCorrection';
  static const invoiceAuditName = 'invoiceAudit';
  static const returnReceiptName = 'returnReceipt';
  static const newPurchaseName = 'newPurchase';
  static const scanName = 'scan';
  static const scanPhotoName = 'scanPhoto';
  static const splashName = 'splash';
  static const loginName = 'login';
  static const galleryName = 'gallery';

  /// The permission each guarded route needs. A route not listed here is
  /// open to every signed-in user. Checks use permissions, never roles.
  static const Map<String, Permission> required = {
    customers: Permission.manageCustomers,
    newSale: Permission.createSalesInvoice,
    newPurchase: Permission.createPurchaseInvoice,
  };

  /// The permission [path] needs, matching the route or any page under it.
  static Permission? permissionFor(String path) {
    final keys = required.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final route in keys) {
      if (path == route || path.startsWith('$route/')) return required[route];
    }
    return null;
  }
}
