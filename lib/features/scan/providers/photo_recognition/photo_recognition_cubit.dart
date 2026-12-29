import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_pipeline.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/scan/data/models/photo_recognition_model.dart';
import 'package:dental_warehouse/features/scan/providers/photo_recognition/photo_recognition_state.dart';
import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/scan/providers/photo_recognition/photo_recognition_state.dart';

/// Recognizes a product from a photo, for products without a barcode.
///
/// 1. The text on the photo is read on the device (Latin, D4).
/// 2. `RecognitionPipeline` runs every recognizer at once: a code on the
///    photo, the text against the catalog, the server's similarity.
/// 3. Each candidate's product is loaded; up to 5 are shown.
/// 4. The worker taps one and confirms. **Nothing is ever chosen or
///    added automatically**, not even a sure match.
///
/// The photo is deleted when the analysis ends, whatever happened.
class PhotoRecognitionCubit extends Cubit<PhotoRecognitionState> {
  new(this._pipeline, this._text, this._products, this._files)
    : super(const PhotoRecognitionState.camera());

  final RecognitionPipeline _pipeline;
  final PhotoTextReader _text;
  final CatalogReader _products;
  final PhotoFiles _files;

  /// The lines read from the last photo.
  List<String> _lines = const [];

  /// The lines to offer for the tapped product: only when the match is weak
  /// (a strong one already recognizes the box).
  List<String> get linesToLink => switch (state) {
    PhotoRecognitionResults(:final candidates, :final selected?)
        when candidates.any(
          (c) =>
              c.product.id == selected &&
              c.confidence == RecognitionConfidence.low,
        ) =>
      _lines,
    _ => const [],
  };

  /// The photo at [path] was taken.
  Future<void> analyse(String path) async {
    if (state is! PhotoRecognitionCamera) {
      await _files.delete(path);
      return;
    }
    _lines = const [];
    emit(const PhotoRecognitionState.analysing());
    try {
      String? text;
      var textFailed = false;
      try {
        text = await _text.read(path);
        _lines = RecognitionTexts.linesOf(text);
        // ML Kit errors are platform exceptions of many types.
        // ignore: avoid_catches_without_on_clauses
      } catch (_) {
        textFailed = true;
      }
      final result = await _pipeline.run(
        CapturedImage(path: path, ocrText: text),
      );
      final failed = {...result.failed, if (textFailed) RecognitionSource.ocr};
      if (failed.length == result.ran.length) {
        _emit(const PhotoRecognitionState.failure());
        return;
      }
      final loaded = await Future.wait([
        for (final c in result.candidates) _products.product(c.productId),
      ]);
      final candidates = [
        for (final (i, c) in result.candidates.indexed)
          if (loaded[i] case Success(:final data))
            PhotoCandidateModel(
              product: data.matching(c.unitId),
              score: c.score,
              sources: c.sources,
            ),
      ];
      _emit(
        candidates.isEmpty
            ? PhotoRecognitionState.empty(failed: Set.unmodifiable(failed))
            : PhotoRecognitionState.results(
                candidates: List.unmodifiable(candidates),
                failed: Set.unmodifiable(failed),
              ),
      );
    } finally {
      await _files.delete(path);
    }
  }

  /// The camera could not take the photo.
  void captureFailed() {
    if (state is PhotoRecognitionCamera) {
      emit(const PhotoRecognitionState.camera(captureFailed: true));
    }
  }

  /// The worker tapped a candidate (tapping it again clears the choice).
  void select(int id) {
    if (state case final PhotoRecognitionResults s) {
      emit(s.copyWith(selected: s.selected == id ? null : id));
    }
  }

  /// "إضافة إلى الفاتورة" / "فتح المنتج" with a product tapped.
  void confirm() {
    if (state case PhotoRecognitionResults(
      :final candidates,
      :final selected?,
    )) {
      final product = candidates
          .map((c) => c.product)
          .firstWhere((p) => p.id == selected);
      emit(
        PhotoRecognitionState.done(
          outcome: PhotoOutcomeModel(product: product),
        ),
      );
    }
  }

  /// "صوّر مرة أخرى".
  void retake() {
    if (state is! PhotoRecognitionAnalysing && state is! PhotoRecognitionDone) {
      emit(const PhotoRecognitionState.camera());
    }
  }

  /// "بحث بالاسم".
  void searchByName() {
    if (state is! PhotoRecognitionDone) {
      emit(
        PhotoRecognitionState.done(
          outcome: PhotoOutcomeModel(searchByName: true, lines: _lines),
        ),
      );
    }
  }

  void _emit(PhotoRecognitionState next) {
    if (!isClosed) emit(next);
  }
}
