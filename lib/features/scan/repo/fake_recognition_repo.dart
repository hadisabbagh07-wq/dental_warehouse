import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';

/// Plays the server's photo identification (`POST /products/identify`).
///
/// With the device's text it ranks the catalog by that text (as the
/// server's model that reads the box would); without it, it returns 4
/// products that have
/// no barcode, picked by the photo's path so the same photo gives the same
/// answer. Scores: .82, .61, .47, .33.
final class FakeRecognitionRepo implements RecognitionRepo {
  new({
    List<ProductModel>? catalog,
    this.latency = const Duration(milliseconds: 900),
  }) : _catalog = catalog ?? fakeCatalog;

  final List<ProductModel> _catalog;
  final Duration latency;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  /// When true every call fails like Laravel while recognition is down:
  /// `503 service_busy`.
  bool busy = false;

  static const busyError = ApiError(
    ApiErrorType.server,
    statusCode: 503,
    code: ApiCodes.serviceBusy,
    message: 'خدمة Gemini مضغوطة حالياً، حاول بعد قليل.',
  );

  /// When set, every call returns this (for screen states in tests).
  ApiResult<List<RecognitionCandidate>>? answer;

  static const _scores = [.82, .61, .47, .33];

  @override
  Future<ApiResult<List<RecognitionCandidate>>> recognize(
    CapturedImage image,
  ) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const Failure(ApiError(ApiErrorType.network));
    if (busy) return const Failure(busyError);
    if (answer case final fixed?) return fixed;
    if (image.path.trim().isEmpty) {
      return const Failure(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          code: ApiCodes.validationFailed,
        ),
      );
    }
    final hint = image.ocrText?.trim() ?? '';
    if (hint.isNotEmpty) {
      final byText = matchOcrText(hint, [
        for (final p in _catalog)
          OcrCatalogEntry(
            productId: p.id,
            name: p.name,
            sku: p.productCode,
            brand: p.manufacturer,
          ),
      ]);
      if (byText.isNotEmpty) {
        return Success([
          for (final c in byText)
            RecognitionCandidate(
              productId: c.productId,
              score: (c.score * .9 * 1000).round() / 1000,
              source: RecognitionSource.similarity,
              reason: 'image+text',
            ),
        ]);
      }
    }
    final unlabeled = _catalog
        .where((p) => p.barcode == null && p.isActive)
        .toList();
    if (unlabeled.isEmpty) return const Success([]);
    final start = _stableHash(image.path) % unlabeled.length;
    return Success([
      for (var i = 0; i < _scores.length && i < unlabeled.length; i++)
        RecognitionCandidate(
          productId: unlabeled[(start + i) % unlabeled.length].id,
          score: _scores[i],
          source: RecognitionSource.similarity,
          reason: 'image',
        ),
    ]);
  }

  /// FNV-1a over the path: the same photo always gives the same answer
  /// (String.hashCode may differ between runs).
  static int _stableHash(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}
