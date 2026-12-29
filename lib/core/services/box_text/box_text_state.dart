import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'box_text_state.freezed.dart';

/// One line read from the photo, as it may be corrected, and whether it is
/// ticked.
typedef BoxLine = ({String text, bool chosen});

/// "ربط نص العلبة بهذا المنتج".
@freezed
sealed class BoxTextState with _$BoxTextState {
  /// Choosing lines. [full]: they do not fit beside the product's
  /// [current] texts, so some of those must be ticked in [removing] first.
  const factory editing({
    required List<BoxLine> lines,
    @Default(<String>[]) List<String> current,
    @Default(<String>{}) Set<String> removing,
    @Default(false) bool full,
    @Default(false) bool saving,
    ApiError? error,
  }) = BoxTextEditing;

  /// Saved; `product.warnings` is what the server noticed.
  const factory saved(ProductModel product) = BoxTextSaved;
}

extension BoxTextEditingX on BoxTextEditing {
  /// The ticked lines, as they would be saved.
  List<String> get chosen => RecognitionTexts.clean([
    for (final line in lines)
      if (line.chosen) line.text,
  ]);

  /// A product has room for `RecognitionTexts.max` texts at most.
  bool get canTickMore =>
      lines.where((l) => l.chosen).length < RecognitionTexts.max;

  /// How many of [current] must still be ticked to make room.
  int get toRemove {
    final over =
        RecognitionTexts.merge(current, chosen, removing: removing).length -
        RecognitionTexts.max;
    return over > 0 ? over : 0;
  }

  bool get canSave => !saving && chosen.isNotEmpty && (!full || toRemove == 0);
}
