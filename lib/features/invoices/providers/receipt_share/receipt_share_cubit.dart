import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_share/receipt_share_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/receipt_share/receipt_share_state.dart';

/// Whether this device has a printer, and the receipt as a PDF.
class ReceiptShareCubit extends Cubit<ReceiptShareState> {
  new(this._settings, this._pdf)
    : super(ReceiptShareState(printerSet: _settings.read().printerSet));

  final PrinterSettingsStore _settings;
  final InvoicePrinter _pdf;

  /// Back from the printer settings: one may be chosen now.
  void refreshPrinter() =>
      emit(state.copyWith(printerSet: _settings.read().printerSet));

  Future<void> share(PrintJob job) async {
    if (state.sharing) return;
    emit(state.copyWith(sharing: true, failed: false));
    final result = await _pdf.print(job);
    if (isClosed) return;
    emit(state.copyWith(sharing: false, failed: result is PrintFailed));
  }
}
