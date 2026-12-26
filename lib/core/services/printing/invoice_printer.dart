import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';

/// The one interface the app prints through (CLAUDE.md section 4). USB,
/// network, Bluetooth and PDF are each a class behind it; adding one
/// changes no caller.
abstract interface class InvoicePrinter {
  /// Prints [job]. Never throws.
  Future<PrintResult> print(PrintJob job);
}
