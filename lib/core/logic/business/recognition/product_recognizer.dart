import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:meta/meta.dart';

/// A photo the worker took, as a file on the device. It is deleted once
/// recognition finishes; it is never kept or sent anywhere except to the
/// recognize endpoint.
@immutable
final class CapturedImage {
  const new({required this.path, this.ocrText});

  final String path;

  /// Text already read on the device, passed to the server as a hint.
  final String? ocrText;

  CapturedImage withOcrText(String text) =>
      CapturedImage(path: path, ocrText: text);
}

/// One way of guessing the product in a photo (CLAUDE.md §4, Open/Closed):
/// `BarcodeRecognizer`, `OcrRecognizer` and `ImageSimilarityRecognizer`
/// implement it; `RecognitionPipeline` runs them all. A new way is a new
/// class, with no change to the others.
///
/// A recognizer may throw (no camera, offline, server error): the
/// pipeline reports its [source] as failed and keeps the others' results.
abstract interface class ProductRecognizer {
  RecognitionSource get source;

  Future<List<RecognitionCandidate>> recognize(CapturedImage image);
}
