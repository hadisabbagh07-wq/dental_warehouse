import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognizer_failure.dart';

/// The server compares the photo with the catalog's pictures
/// (`POST /products/recognize`). Sends a JPEG of at most 1024 px with the
/// device's text as a hint, then deletes that copy. Fails offline: the
/// other recognizers still answer.
final class ImageSimilarityRecognizer implements ProductRecognizer {
  const new(this._repo, this._files);

  final RecognitionRepo _repo;
  final PhotoFiles _files;

  @override
  RecognitionSource get source => RecognitionSource.similarity;

  @override
  Future<List<RecognitionCandidate>> recognize(CapturedImage image) async {
    final small = await _files.shrink(image.path);
    try {
      final result = await _repo.recognize(
        CapturedImage(path: small, ocrText: image.ocrText),
      );
      return switch (result) {
        Success(:final data) => data,
        Failure(:final error) => throw RecognizerFailure(error),
      };
    } finally {
      await _files.delete(small);
    }
  }
}
