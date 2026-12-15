import 'package:dental_warehouse/features/auth/data/models/user_model.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'login_response_model.g.dart';

/// `data` of `POST /auth/login`: a Sanctum token and the user.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
final class LoginResponseModel {
  const new({required this.token, required this.user, this.tokenType});

  factory fromJson(Map<String, Object?> json) =>
      _$LoginResponseModelFromJson(json);

  final String token;

  /// `Bearer`.
  final String? tokenType;
  final UserModel user;
}
