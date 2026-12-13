import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// The server's image similarity (`POST /products/recognize`), used by
/// `ImageSimilarityRecognizer`. Every role.
abstract interface class RecognitionRepo {
  /// At most 5 candidates for the photo at [CapturedImage.path] (already
  /// a JPEG of at most 1024 px), best first, all with
  /// [RecognitionSource.similarity]. An empty list means "no idea". The
  /// photo's [CapturedImage.ocrText] goes along as a hint.
  ///
  /// Errors: `network` / `timeout` offline, `validation` with code
  /// [RecognitionErrors.unreadableImage] for a photo the server cannot use.
  /// Never retried automatically.
  Future<ApiResult<List<RecognitionCandidate>>> recognize(CapturedImage image);
}

abstract final class RecognitionErrors {
  static const unreadableImage = 'unreadable_image';
}
