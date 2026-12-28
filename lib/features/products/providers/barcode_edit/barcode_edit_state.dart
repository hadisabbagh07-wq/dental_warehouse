import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'barcode_edit_state.freezed.dart';

/// The barcode sheet of a product, or of one of its units (admin). The
/// typed text lives in the field itself.
@freezed
sealed class BarcodeEditState with _$BarcodeEditState {
  /// [owner]: who already uses the barcode, so it was not saved.
  /// [fieldError]: the server refused the barcode itself. [error]: any other
  /// failure.
  const factory editing({
    @Default(false) bool saving,
    String? owner,
    String? fieldError,
    ApiError? error,
  }) = BarcodeEditEditing;

  /// Saved or removed: [product] as the server has it now.
  const factory saved(ProductModel product) = BarcodeEditSaved;
}
