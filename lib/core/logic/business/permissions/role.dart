import 'package:freezed_annotation/freezed_annotation.dart';

/// The `role` of a user, with the exact Laravel values
/// (docs/api_contract.md).
///
/// [worker] and [admin] use this app. [superAdmin] uses the web dashboard
/// only: the app signs such a login out at once (ADR-0005).
@JsonEnum(fieldRename: FieldRename.snake)
enum Role {
  superAdmin,
  admin,
  worker;

  /// Whether this role may use the mobile app.
  bool get usesApp => this != superAdmin;
}
