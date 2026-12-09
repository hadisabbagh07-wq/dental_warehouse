import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/features/auth/data/dto/permission_wire.dart';
import 'package:dental_warehouse/features/auth/data/dto/user_dto.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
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

Future<Failure?> parseFailure(Map<String, Object?> j) async =>
    (await runApiCall(() async => UserDto.fromJson(j).toDomain()))
        .failureOrNull;

void main() {
  test('maps a valid user', () {
    final user = UserDto.fromJson(json()).toDomain();
    expect(user.id, const UserId(5));
    expect(user.name, 'هبة');
    expect(user.role, Role.admin);
    expect(user.permissions, {
      Permission.viewDebts,
      Permission.manageCustomers,
    });
  });

  test('unknown permission names are ignored', () {
    final user = UserDto.fromJson(
      json(permissions: ['manage_customers', 'fly_to_moon']),
    ).toDomain();
    expect(user.permissions, {Permission.manageCustomers});
  });

  test('without a permission list the role defaults apply', () {
    final user = UserDto.fromJson(json(role: 'worker', permissions: null))
        .toDomain();
    expect(user.permissions, defaultPermissionsFor(Role.worker));
  });

  test('bad data becomes UnknownFailure, never a crash', () async {
    for (final bad in [
      json(role: 'super_admin'),
      json(id: 0),
      json(id: 'x'),
      json(name: '  '),
      {'id': 1},
    ]) {
      expect(await parseFailure(bad), isA<UnknownFailure>(), reason: '$bad');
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
