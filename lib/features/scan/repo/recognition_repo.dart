import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// The server's photo identification (`POST /products/identify`), used by
/// `ImageSimilarityRecognizer`. Every role.
abstract interface class RecognitionRepo {
  /// At most 5 candidates for the photo at [CapturedImage.path] (already
  /// a JPEG of at most 1024 px), best first, all with
  /// [RecognitionSource.similarity]: the server's ranked `matches`. An
  /// empty list means "no match".
  ///
  /// Errors: `network` / `timeout` offline; `503` with code
  /// `service_busy` while recognition is down (barcode scanning still
  /// works); `422 validation_failed` for a photo the server cannot use.
  /// Never retried automatically.
  Future<ApiResult<List<RecognitionCandidate>>> recognize(CapturedImage image);
}
