import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/features/scan/data/models/recognition_response_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'scan_web_services.g.dart';

/// Laravel recognition endpoint (docs/api_contract.md). A plain POST with
/// no Idempotency-Key, so the retry interceptor never repeats it.
@RestApi()
abstract class ScanWebServices {
  factory(Dio dio) = _ScanWebServices;

  @POST(EndPoints.productsRecognize)
  @MultiPart()
  Future<RecognitionResponseModel> recognize(
    @Part(name: 'image') MultipartFile image, {
    @Part(name: 'ocr_text') String? ocrText,
  });
}
