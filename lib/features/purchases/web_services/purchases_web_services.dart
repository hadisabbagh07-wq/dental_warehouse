import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'purchases_web_services.g.dart';

/// Laravel purchase invoices (admin; docs/api_contract.md "Purchases").
@RestApi()
abstract class PurchasesWebServices {
  factory(Dio dio) = _PurchasesWebServices;

  /// [query] is `PurchasesQueryRequest.toJson()`. List rows have no lines.
  @GET(EndPoints.purchases)
  Future<BaseResponse<PageData<PurchaseModel>>> purchases(
    @Queries() Map<String, dynamic> query,
  );

  @GET(EndPoints.purchase)
  Future<BaseResponse<PurchaseModel>> purchase(@Path('id') int id);

  /// [body] is `PurchaseRequest.toJson()`.
  @POST(EndPoints.purchases)
  Future<BaseResponse<PurchaseModel>> create(@Body() Map<String, dynamic> body);
}
