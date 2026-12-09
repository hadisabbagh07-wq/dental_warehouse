import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:json_annotation/json_annotation.dart';

part 'login_request.g.dart';

/// Body of `POST /auth/login`. Built from validated [Credentials] only.
@JsonSerializable(createFactory: false)
final class LoginRequest {
  new({
    required this.email,
    required this.password,
    this.deviceName = defaultDeviceName,
  });

  factory fromCredentials(Credentials credentials) =>
      LoginRequest(email: credentials.email, password: credentials.password);

  /// Sanctum labels each token with the device that created it.
  static const defaultDeviceName = 'dental_warehouse_mobile';

  final String email;
  final String password;

  @JsonKey(name: 'device_name')
  final String deviceName;

  Map<String, Object?> toJson() => _$LoginRequestToJson(this);

  /// Never prints the password (CLAUDE.md security rules).
  @override
  String toString() => 'LoginRequest($email, ****, $deviceName)';
}
