import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/auth/data/models/permission_wire.dart';
import 'package:dental_warehouse/features/auth/data/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> json({
  Object? id = 5,
  Object? role = 'admin',
  Object? permissions = const ['view_debts', 'manage_customers'],
  Object? name = ' هبة ',
}) => {
  'id': id,
  'name': name,
  'email': 'heba@demo.local',
  'role': role,
  'permissions': ?permissions,
};

Future<ApiError?> parseFailure(Map<String, Object?> j) async =>
    (await ErrorHandler.guard(() async => UserModel.fromJson(j).toAppUser()))
        .errorOrNull;

void main() {
  test('maps a valid user', () {
    final user = UserModel.fromJson(json()).toAppUser();
    expect(user.id, const UserId(5));
    expect(user.name, 'هبة');
    expect(user.role, Role.admin);
    expect(user.permissions, {
      Permission.viewDebts,
      Permission.manageCustomers,
    });
  });

  test('unknown permission names are ignored', () {
    final user = UserModel.fromJson(
      json(permissions: ['manage_customers', 'fly_to_moon']),
    ).toAppUser();
    expect(user.permissions, {Permission.manageCustomers});
  });

  test('without a permission list the role defaults apply', () {
    final user = UserModel.fromJson(json(role: 'worker', permissions: null))
        .toAppUser();
    expect(user.permissions, defaultPermissionsFor(Role.worker));
  });

  test('bad data becomes an unknown ApiError, never a crash', () async {
    for (final bad in [
      json(role: 'super_admin'),
      json(id: 0),
      json(id: 'x'),
      json(name: '  '),
      {'id': 1},
    ]) {
      expect(
        (await parseFailure(bad))?.type,
        ApiErrorType.unknown,
        reason: '$bad',
      );
    }
  });

  test('every permission has a unique wire name that round-trips', () {
    final names = Permission.values.map(permissionToWire).toSet();
    expect(names, hasLength(Permission.values.length));
    for (final p in Permission.values) {
      expect(permissionFromWire(permissionToWire(p)), p);
    }
    for (final r in Role.values) {
      expect(roleFromWire(roleToWire(r)), r);
    }
    expect(roleFromWire('owner'), isNull);
  });
}
