import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/features/auth/data/models/login_response_model.dart';
import 'package:dental_warehouse/features/auth/data/models/user_model.dart';
import 'package:dental_warehouse/features/auth/data/requests/login_request.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'auth_web_services.g.dart';

/// Laravel auth endpoints (docs/api_contract.md). The base URL comes from
/// the app's single Dio (`RequestConfiguration`).
@RestApi()
abstract class AuthWebServices {
  factory(Dio dio) = _AuthWebServices;

  @POST(EndPoints.login)
  Future<BaseResponse<LoginResponseModel>> login(@Body() LoginRequest request);

  @GET(EndPoints.me)
  Future<BaseResponse<UserModel>> me();

  /// Revokes the stored token (the interceptor adds it).
  @POST(EndPoints.logout)
  Future<void> logout();

  /// Revokes [authorization] (`Bearer <token>`), a token that was never
  /// stored: a `super_admin` login (ADR-0005).
  @POST(EndPoints.logout)
  Future<void> revoke(@Header('Authorization') String authorization);
}
