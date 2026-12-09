import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';

/// Every path in the app, in one place.
abstract final class AppRoutes {
  static const home = '/';
  static const products = '/products';
  static const invoices = '/invoices';
  static const customers = '/customers';
  static const settings = '/settings';
  static const newSale = '/invoices/new';
  static const newPurchase = '/purchases/new';
  static const splash = '/splash';
  static const login = '/login';

  /// Dev builds only.
  static const gallery = '/gallery';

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
