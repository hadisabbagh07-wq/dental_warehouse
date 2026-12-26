import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';

/// The permissions of a role: the one place they are decided (ADR-0005).
/// The server sends only the role, and stays the authority: hiding UI is
/// never the security control.
///
/// [Role.superAdmin] gets none: it uses the web dashboard only.
Set<Permission> defaultPermissionsFor(Role role) => switch (role) {
  Role.worker => _worker,
  Role.admin => _admin,
  Role.superAdmin => const {},
};

/// Sell (draft, add, quantity, line price name, finalize full or debt,
/// cancel their own draft),
/// list and add customers, their own invoices, connect the printer.
final Set<Permission> _worker = Set.unmodifiable({
  Permission.createSalesInvoice,
  Permission.cancelDraft,
  Permission.manageCustomers,
  Permission.connectPrinter,
});

/// Everything.
final Set<Permission> _admin = Set.unmodifiable(Permission.values);
