import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/scan/repo/photo_barcode_reader.dart';
import 'package:dental_warehouse/features/scan/repo/recognizer_failure.dart';

/// A barcode or warehouse label that is visible on the photo: a sure
/// match (score 1). Looked up like a scanned code, so offline it answers
/// from the device's catalog.
final class BarcodeRecognizer implements ProductRecognizer {
  const new(this._codes, this._products);

  final PhotoBarcodeReader _codes;
  final CatalogReader _products;

  @override
  RecognitionSource get source => RecognitionSource.barcode;

  @override
  Future<List<RecognitionCandidate>> recognize(CapturedImage image) async {
    final texts = (await _codes.read(image.path)).toSet();
    final found = <RecognitionCandidate>[];
    for (final text in texts) {
      final code = ProductCode.parse(text);
      if (code is InvalidProductCode) continue;
      switch (await _products.byCode(code.value)) {
        case Success(:final data):
          found.add(
            RecognitionCandidate(
              productId: data.id,
              score: 1,
              source: source,
              reason: code.value,
              unitId: data.matchedUnit?.id,
            ),
          );
        case Failure(:final error)
            when error.type == ApiErrorType.notFound ||
                error.code == ApiCodes.misreadCode:
          continue;
        case Failure(:final error):
          throw RecognizerFailure(error);
      }
    }
    return found;
  }
}
