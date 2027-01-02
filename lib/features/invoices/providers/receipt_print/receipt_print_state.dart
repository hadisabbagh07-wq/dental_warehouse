import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'receipt_print_state.freezed.dart';

/// One receipt on this device: how printing it and "مشاركة PDF" went.
@freezed
abstract class ReceiptPrintState with _$ReceiptPrintState {
  const factory({
    /// A printer is chosen on this device.
    required bool printerSet,

    /// How many copies the next print makes.
    @Default(1) int copies,

    /// Two copies were asked for and only the first one printed.
    @Default(false) bool secondCopyLeft,

    /// The receipt is on its way to the printer.
    @Default(false) bool printing,

    /// How the last print ended; null before the first one.
    PrintResult? printed,

    /// The PDF is being made.
    @Default(false) bool sharing,

    /// The last PDF could not be shared.
    @Default(false) bool shareFailed,
  }) = _ReceiptPrintState;
}
