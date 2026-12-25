import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';

/// Builds the printer the settings describe; null when none is chosen.
typedef PrinterFactory = InvoicePrinter? Function(PrinterSettings settings);

/// The printer chosen in "الطابعة" on this device, as it is set now. The
/// app prints through this one only.
final class DevicePrinter implements InvoicePrinter {
  new(this._settings, this._printerOf);

  final PrinterSettingsStore _settings;
  final PrinterFactory _printerOf;
  var _printing = false;

  @override
  Future<PrintResult> print(PrintJob job) async {
    // One receipt at a time: a second tap must not cut into the first.
    if (_printing) return const PrintFailed(PrintFailure.printerBusy);
    final printer = _printerOf(_settings.read());
    if (printer == null) {
      return const PrintFailed(PrintFailure.printerNotFound);
    }
    _printing = true;
    try {
      return await printer.print(job);
    } finally {
      _printing = false;
    }
  }
}
