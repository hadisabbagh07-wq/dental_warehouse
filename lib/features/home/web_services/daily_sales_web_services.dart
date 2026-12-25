import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'daily_sales_web_services.g.dart';

/// The one report the app shows (docs/api_contract.md "Daily sales").
@RestApi()
abstract class DailySalesWebServices {
  factory(Dio dio) = _DailySalesWebServices;

  /// Without `date` the server answers its own current day.
  @GET(EndPoints.dailySales)
  Future<BaseResponse<DailySalesModel>> today();
}
