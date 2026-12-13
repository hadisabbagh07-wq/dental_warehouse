import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';

/// The Latin text read on the device ([CapturedImage.ocrText]) matched
/// against the catalog ([matchOcrText]). Works offline.
final class OcrRecognizer implements ProductRecognizer {
  const new(this._catalog);

  final OcrCatalogSource _catalog;

  @override
  RecognitionSource get source => RecognitionSource.ocr;

  @override
  Future<List<RecognitionCandidate>> recognize(CapturedImage image) async {
    final text = image.ocrText?.trim() ?? '';
    if (text.isEmpty) return const [];
    return matchOcrText(text, await _catalog.entries());
  }
}
