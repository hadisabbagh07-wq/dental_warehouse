import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('defaultPermissionsFor', () {
    test('a worker sells and manages customers basic data only', () {
      expect(defaultPermissionsFor(Role.worker), {
        Permission.createSalesInvoice,
        Permission.manageCustomers,
      });
    });

    test('an admin has every permission', () {
      expect(defaultPermissionsFor(Role.admin), Permission.values.toSet());
    });

    test('admin-only customer permissions are not given to workers', () {
      final worker = defaultPermissionsFor(Role.worker);
      for (final p in [
        Permission.editCreditLimit,
        Permission.viewDebts,
        Permission.deleteCustomer,
        Permission.viewWholesalePrice,
        Permission.sellBelowCost,
      ]) {
        expect(worker, isNot(contains(p)));
      }
    });

    test('the returned set cannot be modified', () {
      expect(
        () => defaultPermissionsFor(Role.worker).add(Permission.viewDebts),
        throwsUnsupportedError,
      );
    });
  });
}
