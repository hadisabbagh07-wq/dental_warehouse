import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/box_text/box_text_state.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/core/services/box_text/box_text_state.dart';

/// Adds lines read from a photo to a product's recognition texts (admin).
///
/// The server replaces the whole list, so the product is read again right
/// before saving and the ticked lines go after what it has now. Nothing is
/// taken off the product unless the admin ticks it.
class BoxTextCubit extends Cubit<BoxTextState> {
  new(this._editor, this.productId, List<String> lines)
    : super(
        BoxTextState.editing(
          lines: [for (final text in lines) (text: text, chosen: false)],
        ),
      );

  final ProductEditor _editor;
  final int productId;

  void toggle(int index) => _line(
    index,
    (s, line) => (text: line.text, chosen: !line.chosen && s.canTickMore),
  );

  /// Correcting a line ticks it.
  void edit(int index, String text) => _line(
    index,
    (s, line) => (text: text, chosen: line.chosen || s.canTickMore),
  );

  void _line(int index, BoxLine Function(BoxTextEditing, BoxLine) change) {
    final s = state;
    if (s is! BoxTextEditing || s.saving) return;
    emit(
      s.copyWith(
        lines: [...s.lines]..[index] = change(s, s.lines[index]),
        error: null,
      ),
    );
  }

  /// One of the product's own texts, to make room.
  void toggleRemoval(String text) {
    final s = state;
    if (s is! BoxTextEditing || s.saving) return;
    final removing = {...s.removing};
    if (!removing.remove(text)) removing.add(text);
    emit(s.copyWith(removing: removing, error: null));
  }

  /// From "what to remove" back to the lines.
  void back() {
    final s = state;
    if (s is! BoxTextEditing || s.saving) return;
    emit(s.copyWith(full: false, removing: const {}, error: null));
  }

  Future<void> save() async {
    final s = state;
    if (s is! BoxTextEditing || !s.canSave) return;
    final saving = s.copyWith(saving: true, error: null);
    emit(saving);
    final latest = await _editor.latest(productId);
    if (isClosed) return;
    if (latest case Failure(:final error)) {
      return emit(saving.copyWith(saving: false, error: error));
    }
    final product = latest.dataOrNull!;
    final current = product.recognitionTexts;
    final now = saving.copyWith(
      current: current,
      removing: s.removing.intersection(current.toSet()),
    );
    if (now.toRemove > 0) {
      return emit(now.copyWith(saving: false, full: true));
    }
    final texts = RecognitionTexts.merge(
      current,
      now.chosen,
      removing: now.removing,
    );
    if (listEquals(texts, current)) return emit(BoxTextState.saved(product));
    final result = await _editor.setRecognitionTexts(productId, texts);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => BoxTextState.saved(data),
      Failure(:final error) => now.copyWith(saving: false, error: error),
    });
  }
}
