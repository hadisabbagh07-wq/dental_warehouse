import 'package:freezed_annotation/freezed_annotation.dart';

part 'receipt_share_state.freezed.dart';

/// Whether a receipt can print on this device, and how "مشاركة PDF" goes.
@freezed
abstract class ReceiptShareState with _$ReceiptShareState {
  const factory({
    /// An admin chose a printer for this device.
    required bool printerSet,

    /// The PDF is being made.
    @Default(false) bool sharing,

    /// The last PDF could not be shared.
    @Default(false) bool failed,
  }) = _ReceiptShareState;
}
