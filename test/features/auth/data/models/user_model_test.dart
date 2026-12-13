import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/auth/data/models/login_response_model.dart';
import 'package:dental_warehouse/features/auth/data/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/api_fixtures.dart';

Map<String, Object?> json({
  Object? id = 5,
  Object? role = 'admin',
  Object? name = ' هبة ',
}) => {
  'id': id,
  'name': name,
  'email': 'heba@example.com',
  'phone': '0933000002',
  'role': role,
  'role_label': 'أدمن',
  'is_active': true,
};

Future<ApiError?> parseFailure(Map<String, Object?> j) async =>
    (await ErrorHandler.guard(() async => UserModel.fromJson(j).toAppUser()))
        .errorOrNull;

void main() {
  test('maps a valid user; permissions come from the role only', () {
    final model = UserModel.fromJson(json());
    expect(model.roleLabel, 'أدمن');
    expect(model.phone, '0933000002');
    final user = model.toAppUser();
    expect(user.id, const UserId(5));
    expect(user.name, 'هبة');
    expect(user.role, Role.admin);
    expect(user.permissions, defaultPermissionsFor(Role.admin));
  });

  test('roles use the exact Laravel values', () {
    expect(UserModel.fromJson(json(role: 'worker')).role, Role.worker);
    expect(UserModel.fromJson(json()).role, Role.admin);
    expect(UserModel.fromJson(json(role: 'super_admin')).role, Role.superAdmin);
    expect(
      UserModel.fromJson(json(role: 'super_admin')).toJson()['role'],
      'super_admin',
    );
    expect(Role.superAdmin.usesApp, isFalse);
    expect(Role.worker.usesApp && Role.admin.usesApp, isTrue);
    expect(defaultPermissionsFor(Role.superAdmin), isEmpty);
  });

  test('the collection login and me examples parse', () {
    for (final (name, role) in [
      ('login_admin_reception__success_200', Role.admin),
      ('login_super_admin__success_200', Role.superAdmin),
      ('login_worker__success_200', Role.worker),
      ('login_worker_2__success_200', Role.worker),
    ]) {
      final login = LoginResponseModel.fromJson(
        apiData('01_auth/$name')! as Map<String, Object?>,
      );
      expect(login.token, 'test-token', reason: name);
      expect(login.tokenType, 'Bearer', reason: name);
      expect(login.user.role, role, reason: name);
      expect(login.user.roleLabel, isNotEmpty, reason: name);
    }
    final me = UserModel.fromJson(
      apiData('01_auth/my_profile__success_200')! as Map<String, Object?>,
    );
    expect((me.id, me.role, me.isActive), (3, Role.worker, true));
  });

  test('bad data becomes an unknown ApiError, never a crash', () async {
    for (final bad in [
      json(role: 'owner'),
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
}
