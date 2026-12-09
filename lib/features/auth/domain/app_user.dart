import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_user.freezed.dart';

/// A user's server id, typed so it cannot be mixed up with other ids.
extension type const UserId(int value);

/// The signed-in user.
@freezed
abstract class AppUser with _$AppUser {
  const factory({
    required UserId id,
    required String name,
    required String email,
    required Role role,
    required Set<Permission> permissions,
  }) = _AppUser;

  const new _();

  /// Whether the user may do [permission]. UI checks go through this,
  /// never through [role].
  bool can(Permission permission) => permissions.contains(permission);
}
