import 'package:dental_warehouse/features/auth/data/models/user_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'me_response_model.freezed.dart';
part 'me_response_model.g.dart';

/// Response of `GET /auth/me`: `{ "data": user }`.
@freezed
abstract class MeResponseModel with _$MeResponseModel {
  const factory({required UserModel data}) = _MeResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$MeResponseModelFromJson(json);
}
