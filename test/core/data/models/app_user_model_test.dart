import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const worker = AppUserModel(
    id: UserId(1),
    name: 'سامر',
    email: 'worker@demo.local',
    role: Role.worker,
    permissions: {Permission.createSalesInvoice, Permission.manageCustomers},
  );

  test('can() answers from the granted permissions, not the role', () {
    expect(worker.can(Permission.manageCustomers), isTrue);
    expect(worker.can(Permission.viewDebts), isFalse);

    final promoted = worker.copyWith(
      permissions: {...worker.permissions, Permission.viewDebts},
    );
    expect(promoted.role, Role.worker);
    expect(promoted.can(Permission.viewDebts), isTrue);
  });

  test('users with the same data are equal', () {
    const same = AppUserModel(
      id: UserId(1),
      name: 'سامر',
      email: 'worker@demo.local',
      role: Role.worker,
      permissions: {Permission.manageCustomers, Permission.createSalesInvoice},
    );
    expect(same, worker);
    expect(same.hashCode, worker.hashCode);
    expect(worker.copyWith(id: const UserId(2)), isNot(worker));
  });

  test('UserId wraps the server id', () {
    expect(const UserId(7).value, 7);
    expect(const UserId(7), const UserId(7));
  });
}
