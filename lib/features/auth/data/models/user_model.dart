import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'user_model.g.dart';

/// The `user` object of the API, as sent (docs/api_contract.md).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class UserModel {
  const new({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.roleLabel,
    this.phone,
    this.isActive = true,
  });

  factory fromJson(Map<String, Object?> json) => _$UserModelFromJson(json);

  final int id;
  final String name;
  final String email;
  final String? phone;
  final Role role;
  final String? roleLabel;
  final bool isActive;

  Map<String, Object?> toJson() => _$UserModelToJson(this);

  /// Validates at the boundary. Throws [InvalidDataException] for values the
  /// app cannot trust (`ErrorHandler.guard` turns it into an `ApiError`).
  /// Permissions come from the role, in one place
  /// ([defaultPermissionsFor]).
  AppUserModel toAppUser() {
    if (id <= 0) throw const InvalidDataException('user id must be > 0');
    if (name.trim().isEmpty || email.trim().isEmpty) {
      throw const InvalidDataException('user name and email are required');
    }
    return AppUserModel(
      id: UserId(id),
      name: name.trim(),
      email: email.trim(),
      role: role,
      permissions: defaultPermissionsFor(role),
    );
  }
}
