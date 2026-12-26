import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_share/receipt_share_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/receipt_share/receipt_share_state.dart';

/// The receipt on a device without a printer: share it as a PDF.
class ReceiptShareCubit extends Cubit<ReceiptShareState> {
  new(PrinterSettingsStore settings, this._pdf)
    : super(ReceiptShareState(printerSet: settings.read().printerSet));

  final InvoicePrinter _pdf;

  Future<void> share(PrintJob job) async {
    if (state.sharing) return;
    emit(state.copyWith(sharing: true, failed: false));
    final result = await _pdf.print(job);
    if (isClosed) return;
    emit(state.copyWith(sharing: false, failed: result is PrintFailed));
  }
}
