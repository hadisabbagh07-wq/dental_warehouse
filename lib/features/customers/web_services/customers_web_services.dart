import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/features/customers/data/requests/customer_request.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'customers_web_services.g.dart';

/// Laravel customer endpoints (docs/api_contract.md). The base URL comes
/// from the app's single Dio (`RequestConfiguration`).
@RestApi()
abstract class CustomersWebServices {
  factory(Dio dio) = _CustomersWebServices;

  /// [search] and [priceTier] are left out when `null`.
  @GET(EndPoints.customers)
  Future<BaseResponse<PageData<CustomerModel>>> list({
    @Query('search') String? search,
    @Query('price_tier') String? priceTier,
    @Query('page') int page = 1,
  });

  @GET(EndPoints.customer)
  Future<BaseResponse<CustomerModel>> get(@Path('id') int id);

  @POST(EndPoints.customers)
  Future<BaseResponse<CustomerModel>> create(@Body() CustomerRequest body);

  @PUT(EndPoints.customer)
  Future<BaseResponse<CustomerModel>> update(
    @Path('id') int id,
    @Body() CustomerRequest body,
  );

  /// `data` is `null`.
  @DELETE(EndPoints.customer)
  Future<BaseResponse<Object?>> delete(@Path('id') int id);
}
