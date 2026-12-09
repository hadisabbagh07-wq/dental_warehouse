import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/features/auth/data/models/login_response_model.dart';
import 'package:dental_warehouse/features/auth/data/models/me_response_model.dart';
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
  Future<LoginResponseModel> login(@Body() LoginRequest request);

  @GET(EndPoints.me)
  Future<MeResponseModel> me();

  @POST(EndPoints.logout)
  Future<void> logout();
}
