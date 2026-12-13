import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'login_request.g.dart';

/// Body of `POST /auth/login`: `{email, password}` exactly as the
/// collection sends it. Built from validated [Credentials] only.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false)
final class LoginRequest {
  const new({required this.email, required this.password});

  factory fromCredentials(Credentials credentials) =>
      LoginRequest(email: credentials.email, password: credentials.password);

  final String email;
  final String password;

  Map<String, Object?> toJson() => _$LoginRequestToJson(this);

  /// Never prints the password (CLAUDE.md security rules).
  @override
  String toString() => 'LoginRequest($email, ****)';
}
