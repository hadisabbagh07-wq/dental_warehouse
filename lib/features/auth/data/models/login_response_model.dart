import 'package:dental_warehouse/features/auth/data/models/user_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'login_response_model.freezed.dart';
part 'login_response_model.g.dart';

/// Response of `POST /auth/login`: a Sanctum token and the user.
@freezed
abstract class LoginResponseModel with _$LoginResponseModel {
  const factory({required String token, required UserModel user}) =
      _LoginResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$LoginResponseModelFromJson(json);
}
