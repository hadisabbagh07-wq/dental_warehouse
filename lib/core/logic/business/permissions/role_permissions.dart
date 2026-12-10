import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';

/// The permissions a role has when the server sends only the role.
///
/// When the server sends a permission list, that list wins.
Set<Permission> defaultPermissionsFor(Role role) => switch (role) {
  Role.worker => _worker,
  Role.admin => _admin,
};

final Set<Permission> _worker = Set.unmodifiable({
  Permission.createSalesInvoice,
  Permission.manageCustomers,
  Permission.createReturn,
});

final Set<Permission> _admin = Set.unmodifiable(Permission.values);
