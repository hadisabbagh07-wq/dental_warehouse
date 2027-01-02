import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_print/receipt_print_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/receipt_print/receipt_print_state.dart';

/// Prints one receipt on this device's printer, or shares it as a PDF. It
/// has no repo: what it prints is saved already, and no failure here can
/// touch it.
class ReceiptPrintCubit extends Cubit<ReceiptPrintState> {
  new(this._settings, this._printer, this._pdf, this._job, {int copies = 1})
    : super(
        ReceiptPrintState(
          printerSet: _settings.read().printerSet,
          copies: copies,
        ),
      );

  final PrinterSettingsStore _settings;
  final InvoicePrinter _printer;
  final InvoicePrinter _pdf;

  /// Turns into a reprint once it printed, so that another copy never
  /// opens the cash drawer. Both print the same image.
  PrintJob _job;

  /// Back from the printer settings: one may be chosen now.
  void refreshPrinter() =>
      emit(state.copyWith(printerSet: _settings.read().printerSet));

  /// Prints the copies that are left, each as a job of its own, and stops
  /// at the first that fails. Leaving the screen does not stop it.
  Future<void> print() async {
    if (state.printing || !state.printerSet) return;
    emit(state.copyWith(printing: true, printed: null));
    final asked = state.copies;
    var left = asked;
    PrintResult result;
    do {
      result = await _printer.print(_job);
      if (result is PrintDone) {
        _job = _job.asReprint();
        left--;
      }
    } while (result is PrintDone && left > 0);
    if (isClosed) return;
    emit(
      state.copyWith(
        printing: false,
        printed: result,
        copies: left == 0 ? 1 : left,
        secondCopyLeft: left > 0 && (state.secondCopyLeft || left < asked),
      ),
    );
  }

  Future<void> share() async {
    if (state.sharing) return;
    emit(state.copyWith(sharing: true, shareFailed: false));
    final result = await _pdf.print(_job);
    if (isClosed) return;
    emit(state.copyWith(sharing: false, shareFailed: result is PrintFailed));
  }
}
