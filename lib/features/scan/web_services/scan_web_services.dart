import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/features/scan/data/models/identification_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'scan_web_services.g.dart';

/// Laravel product identification (docs/api_contract.md). A POST: never
/// retried automatically.
@RestApi()
abstract class ScanWebServices {
  factory(Dio dio) = _ScanWebServices;

  /// The photo as `image` (multipart).
  @POST(EndPoints.productsIdentify)
  @MultiPart()
  Future<BaseResponse<IdentificationModel>> identify(
    @Part(name: 'image') MultipartFile image,
  );
}
