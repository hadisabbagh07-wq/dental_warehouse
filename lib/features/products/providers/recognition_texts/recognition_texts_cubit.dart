import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/recognition_texts/recognition_texts_state.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/recognition_texts/recognition_texts_state.dart';

/// Edits the recognition texts of [product] (admin). The whole list is
/// saved at once.
class RecognitionTextsCubit extends Cubit<RecognitionTextsState> {
  new(this._editor, this.product)
    : super(RecognitionTextsState.editing(texts: product.recognitionTexts));

  final ProductEditor _editor;
  final ProductModel product;

  bool get canSave => switch (state) {
    RecognitionTextsEditing(:final saving, :final texts) =>
      !saving &&
          !listEquals(RecognitionTexts.clean(texts), product.recognitionTexts),
    RecognitionTextsSaved() => false,
  };

  /// The fields changed: the last refusal is no longer about them.
  void edit(List<String> texts) {
    if (state case RecognitionTextsEditing(saving: false)) {
      emit(RecognitionTextsState.editing(texts: texts));
    }
  }

  Future<void> save() async {
    final s = state;
    if (s is! RecognitionTextsEditing || !canSave) return;
    emit(s.copyWith(saving: true, fieldError: null, error: null));
    final result = await _editor.setRecognitionTexts(
      product.id,
      RecognitionTexts.clean(s.texts),
    );
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(RecognitionTextsState.saved(data));
      case Failure(:final error):
        final refused = RecognitionTexts.errorIn(error.fieldErrors);
        emit(
          s.copyWith(
            fieldError: refused,
            error: refused == null ? error : null,
          ),
        );
    }
  }
}
