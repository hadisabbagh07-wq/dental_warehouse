import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'recognition_texts_state.freezed.dart';

/// "نصوص العلبة" of a saved product.
@freezed
sealed class RecognitionTextsState with _$RecognitionTextsState {
  /// [fieldError]: what the server says about the texts. [error]: a failure
  /// that is not about them.
  const factory editing({
    required List<String> texts,
    @Default(false) bool saving,
    String? fieldError,
    ApiError? error,
  }) = RecognitionTextsEditing;

  /// Saved; `product.warnings` is what the server noticed.
  const factory saved(ProductModel product) = RecognitionTextsSaved;
}
