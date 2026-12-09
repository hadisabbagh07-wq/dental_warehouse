import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/auth/data/models/permission_wire.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_model.freezed.dart';
part 'user_model.g.dart';

/// The `user` object of the API, as sent (docs/api_contract.md).
@freezed
abstract class UserModel with _$UserModel {
  const factory({
    required int id,
    required String name,
    required String email,
    required String role,

    /// Absent on older servers: the role's defaults apply.
    List<String>? permissions,
  }) = _UserModel;

  const new _();

  factory fromJson(Map<String, Object?> json) => _$UserModelFromJson(json);

  /// Validates at the boundary. Throws [InvalidDataException] for values
  /// the app cannot trust (`ErrorHandler.guard` turns it into an
  /// `ApiError`). Unknown permission names are ignored (a newer server may
  /// add some).
  AppUserModel toAppUser() {
    final parsedRole = roleFromWire(role);
    if (parsedRole == null) {
      throw InvalidDataException('unknown role "$role"');
    }
    if (id <= 0) throw const InvalidDataException('user id must be > 0');
    if (name.trim().isEmpty || email.trim().isEmpty) {
      throw const InvalidDataException('user name and email are required');
    }
    final granted = permissions;
    return AppUserModel(
      id: UserId(id),
      name: name.trim(),
      email: email.trim(),
      role: parsedRole,
      permissions: granted == null
          ? defaultPermissionsFor(parsedRole)
          : granted.map(permissionFromWire).nonNulls.toSet(),
    );
  }
}
