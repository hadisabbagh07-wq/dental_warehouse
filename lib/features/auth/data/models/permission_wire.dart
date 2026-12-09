import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';

/// Names used by the API (docs/api_contract.md). Explicit, so renaming an
/// enum value never changes the contract.
String permissionToWire(Permission permission) => switch (permission) {
  Permission.viewWholesalePrice => 'view_wholesale_price',
  Permission.manageProducts => 'manage_products',
  Permission.createSalesInvoice => 'create_sales_invoice',
  Permission.createPurchaseInvoice => 'create_purchase_invoice',
  Permission.manageCustomers => 'manage_customers',
  Permission.editCreditLimit => 'edit_credit_limit',
  Permission.viewDebts => 'view_debts',
  Permission.deleteCustomer => 'delete_customer',
  Permission.recordPayment => 'record_payment',
  Permission.sellBelowCost => 'sell_below_cost',
  Permission.createReturn => 'create_return',
  Permission.correctPayment => 'correct_payment',
};

final Map<String, Permission> _byWire = {
  for (final p in Permission.values) permissionToWire(p): p,
};

/// `null` for a name this app version does not know yet.
Permission? permissionFromWire(String name) => _byWire[name];

String roleToWire(Role role) => role.name;

/// `null` for an unknown role.
Role? roleFromWire(String name) =>
    Role.values.where((r) => r.name == name).firstOrNull;
