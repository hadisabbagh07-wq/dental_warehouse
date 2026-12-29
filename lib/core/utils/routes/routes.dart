import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';

/// Every route path and name in the app, in one place. Navigate by name
/// (`context.goNamed` / `pushNamed`); paths are for the router and the
/// redirect rules.
abstract final class Routes {
  static const home = '/';
  static const products = '/products';

  /// Inside the Products tab: back returns to the catalog as it was.
  static const productDetails = '/products/:id';

  /// "إضافة منتج" (admin), over the shell. Declared before the shell so
  /// `new` is never read as a product id.
  static const productNew = '/products/new';

  /// The photos of a saved product (admin).
  static const productPhotos = '/products/:id/photos';

  /// The packaging units of a saved product (admin).
  static const productUnits = '/products/:id/units';
  static const invoices = '/invoices';
  static const customers = '/customers';
  static const customerNew = '/customers/new';
  static const customerDetails = '/customers/:id';
  static const customerEdit = '/customers/:id/edit';

  /// A customer's balance and open invoices (Admin; the server answers a
  /// worker with `403`).
  static const customerAccount = '/customers/:id/account';
  static const settings = '/settings';

  /// "الطابعة": this device's printer. Every seller connects it;
  /// only an admin changes the paper width and the cash drawer.
  static const printerSettings = '/settings/printer';
  static const newSale = '/invoices/new';

  /// The seller's open drafts, over the shell. Declared before
  /// [invoiceDetails] so `drafts` is never read as an id.
  static const openDrafts = '/invoices/drafts';

  /// Purchase invoices (admin), over the shell. `new` comes before `:id`.
  static const purchases = '/purchases';
  static const purchaseDetails = '/purchases/:id';

  /// Right after a save; the invoice travels as `extra`.
  static const saleReceipt = '/invoices/:id/receipt';

  /// A saved invoice, over the shell (the list keeps its place). Declared
  /// after [newSale] so `new` is never read as an id.
  static const invoiceDetails = '/invoices/:id';

  /// Return goods from a final invoice; closes with the new invoice id.
  static const saleReturn = '/invoices/:id/return';

  /// "تسديد دين" on an invoice; closes with a `DebtReceipt`.
  static const debtPayment = '/invoices/:id/pay';

  /// "حالة الدفع" (مدفوعة / دين) on a final invoice; closes with `true`
  /// after a change.
  static const paymentStatus = '/invoices/:id/payment-status';

  /// Right after a debt payment; the `DebtReceipt` travels as `extra`.
  static const paymentReceipt = '/invoices/:id/payment-receipt';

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
  static const productNewName = 'productNew';
  static const productPhotosName = 'productPhotos';
  static const productUnitsName = 'productUnits';
  static const invoicesName = 'invoices';
  static const customersName = 'customers';
  static const customerNewName = 'customerNew';
  static const customerDetailsName = 'customerDetails';
  static const customerEditName = 'customerEdit';
  static const customerAccountName = 'customerAccount';
  static const settingsName = 'settings';
  static const printerSettingsName = 'printerSettings';
  static const newSaleName = 'newSale';
  static const openDraftsName = 'openDrafts';
  static const saleReceiptName = 'saleReceipt';
  static const invoiceDetailsName = 'invoiceDetails';
  static const saleReturnName = 'saleReturn';
  static const debtPaymentName = 'debtPayment';
  static const paymentReceiptName = 'paymentReceipt';
  static const paymentStatusName = 'paymentStatus';
  static const newPurchaseName = 'newPurchase';
  static const purchasesName = 'purchases';
  static const purchaseDetailsName = 'purchaseDetails';
  static const scanName = 'scan';
  static const scanPhotoName = 'scanPhoto';
  static const splashName = 'splash';
  static const loginName = 'login';
  static const galleryName = 'gallery';

  /// The permission each guarded route needs. A route not listed here is
  /// open to every signed-in user. Checks use permissions, never roles.
  static const Map<String, Permission> required = {
    customers: Permission.manageCustomers,
    customerEdit: Permission.editCustomer,
    customerAccount: Permission.viewDebts,
    newSale: Permission.createSalesInvoice,
    openDrafts: Permission.createSalesInvoice,
    saleReturn: Permission.createReturn,
    debtPayment: Permission.recordPayment,
    paymentReceipt: Permission.recordPayment,
    paymentStatus: Permission.changePaymentStatus,
    purchases: Permission.managePurchases,
    newPurchase: Permission.managePurchases,
    productNew: Permission.addProduct,
    productPhotos: Permission.editProductPhotos,
    productUnits: Permission.editProductUnits,
    printerSettings: Permission.connectPrinter,
  };

  /// The permission [path] needs: that of the longest guarded route that
  /// [path] is or lies under. A `:param` segment matches any one segment,
  /// so `/invoices/7/return` needs what [saleReturn] needs.
  static Permission? permissionFor(String path) {
    final keys = required.keys.toList()
      ..sort((a, b) => _segments(b).length.compareTo(_segments(a).length));
    final parts = _segments(path);
    for (final route in keys) {
      final pattern = _segments(route);
      if (pattern.length > parts.length) continue;
      var match = true;
      for (var i = 0; i < pattern.length && match; i++) {
        match = pattern[i].startsWith(':') || pattern[i] == parts[i];
      }
      if (match) return required[route];
    }
    return null;
  }

  static List<String> _segments(String path) =>
      path.split('/').where((s) => s.isNotEmpty).toList();
}
