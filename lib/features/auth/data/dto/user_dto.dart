import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/features/auth/data/dto/permission_wire.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_dto.freezed.dart';
part 'user_dto.g.dart';

/// The `user` object of the API.
@freezed
abstract class UserDto with _$UserDto {
  const factory({
    required int id,
    required String name,
    required String email,
    required String role,
    List<String>? permissions,
  }) = _UserDto;

  const new _();

  factory fromJson(Map<String, Object?> json) => _$UserDtoFromJson(json);

  /// Throws [DtoValidationException] for values the app cannot trust.
  /// Unknown permission names are ignored (a newer server may add some);
  /// without a list, the role's default permissions apply.
  AppUser toDomain() {
    final parsedRole = roleFromWire(role);
    if (parsedRole == null) {
      throw DtoValidationException('unknown role "$role"');
    }
    if (id <= 0) throw const DtoValidationException('user id must be > 0');
    if (name.trim().isEmpty || email.trim().isEmpty) {
      throw const DtoValidationException('user name and email are required');
    }
    final granted = permissions;
    return AppUser(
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

/// Response of `POST /auth/login`.
@freezed
abstract class LoginResponseDto with _$LoginResponseDto {
  const factory({required String token, required UserDto user}) =
      _LoginResponseDto;

  factory fromJson(Map<String, Object?> json) =>
      _$LoginResponseDtoFromJson(json);
}
