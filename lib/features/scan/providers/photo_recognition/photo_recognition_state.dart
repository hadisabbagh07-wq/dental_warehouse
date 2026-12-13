import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/scan/data/models/photo_recognition_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'photo_recognition_state.freezed.dart';

@freezed
sealed class PhotoRecognitionState with _$PhotoRecognitionState {
  /// The camera is open. [captureFailed] after a photo could not be
  /// taken.
  const factory camera({@Default(false) bool captureFailed}) =
      PhotoRecognitionCamera;

  /// The photo is being read and compared.
  const factory analysing() = PhotoRecognitionAnalysing;

  /// Up to 5 products, best first. Nothing is chosen until the worker
  /// taps one ([selected]) and confirms. [failed] names the ways that
  /// could not run (similarity offline: device results only).
  const factory results({
    required List<PhotoCandidateModel> candidates,
    required Set<RecognitionSource> failed,
    ProductId? selected,
  }) = PhotoRecognitionResults;

  /// Nothing matched.
  const factory empty({required Set<RecognitionSource> failed}) =
      PhotoRecognitionEmpty;

  /// No way of recognizing could run.
  const factory failure() = PhotoRecognitionFailure;

  /// The screen closes with [outcome].
  const factory done({required PhotoOutcomeModel outcome}) =
      PhotoRecognitionDone;
}
