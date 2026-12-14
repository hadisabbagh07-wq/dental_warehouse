import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/features/exchange_rate/data/models/exchange_rate_response_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'exchange_rate_web_services.g.dart';

@RestApi()
abstract class ExchangeRateWebServices {
  factory(Dio dio) = _ExchangeRateWebServices;

  @GET(EndPoints.exchangeRateCurrent)
  Future<BaseResponse<ExchangeRateResponseModel>> current();
}
