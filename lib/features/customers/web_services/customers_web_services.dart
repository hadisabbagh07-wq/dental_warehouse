import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/features/customers/data/models/customer_envelope_model.dart';
import 'package:dental_warehouse/features/customers/data/models/customer_list_response_model.dart';
import 'package:dental_warehouse/features/customers/data/requests/credit_limit_request.dart';
import 'package:dental_warehouse/features/customers/data/requests/customer_request.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'customers_web_services.g.dart';

/// Laravel customer endpoints (docs/api_contract.md). The base URL comes
/// from the app's single Dio (`RequestConfiguration`).
@RestApi()
abstract class CustomersWebServices {
  factory(Dio dio) = _CustomersWebServices;

  /// [query] is left out when `null`.
  @GET(EndPoints.customers)
  Future<CustomerListResponseModel> list(
    @Query('q') String? query,
    @Query('page') int page,
  );

  @GET(EndPoints.customer)
  Future<CustomerEnvelopeModel> get(@Path('id') int id);

  @POST(EndPoints.customers)
  Future<CustomerEnvelopeModel> create(@Body() CustomerRequest body);

  @PATCH(EndPoints.customer)
  Future<CustomerEnvelopeModel> update(
    @Path('id') int id,
    @Body() CustomerRequest body,
  );

  @PATCH(EndPoints.customerCreditLimit)
  Future<CustomerEnvelopeModel> setCreditLimit(
    @Path('id') int id,
    @Body() CreditLimitRequest body,
  );

  @DELETE(EndPoints.customer)
  Future<void> delete(@Path('id') int id);
}
