import 'dart:async';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_connection.dart';
import 'package:dental_warehouse/core/services/printing/receipt_renderer.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';

/// The counter's printer, as Android might list it.
const counterPrinter = UsbPrinterId(
  vendorId: 0x1FC9,
  productId: 0x2016,
  name: 'USB Printing Support',
);

/// Prints nothing and remembers what it was asked. Answers [next] one by
/// one, then [result]; while [gate] is set, every print waits for it.
final class FakePrinter implements InvoicePrinter {
  final List<PrintJob> jobs = [];
  final List<PrintResult> next = [];
  PrintResult result = const PrintDone();
  Completer<void>? gate;

  @override
  Future<PrintResult> print(PrintJob job) async {
    jobs.add(job);
    if (gate case final g?) await g.future;
    return next.isEmpty ? result : next.removeAt(0);
  }
}

/// A USB port without a cable: [plugIn] and [unplug] play one.
final class FakeUsbPort implements UsbPrinterPort {
  final List<UsbPrinterId> plugged = [];
  final _changes = StreamController<void>.broadcast(sync: true);

  /// Makes [open] fail.
  PrintFailure? openFailure;

  /// While set, looking for printers waits for it.
  Completer<void>? gate;
  FakeConnectionToPrinter connection = FakeConnectionToPrinter();

  void plugIn(UsbPrinterId printer) {
    plugged.add(printer);
    _changes.add(null);
  }

  void unplug(UsbPrinterId printer) {
    plugged.remove(printer);
    _changes.add(null);
  }

  bool get isWatched => _changes.hasListener;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<UsbPrinterId>> printers() async {
    if (gate case final g?) await g.future;
    return [...plugged];
  }

  @override
  Future<PrinterConnection> open(UsbPrinterId printer) async {
    if (openFailure case final failure?) throw PrinterException(failure);
    if (!plugged.contains(printer)) {
      throw const PrinterException(PrintFailure.printerNotFound);
    }
    return connection;
  }
}

/// Collects the bytes. [problems] answers one status question after the
/// other (then "ok"); [breakAt] makes that write, and [askFailure] every
/// question after a write, fail.
final class FakeConnectionToPrinter implements PrinterConnection {
  final List<Uint8List> written = [];
  final List<PrinterProblem> problems = [];
  int? breakAt;
  PrintFailure breakFailure = PrintFailure.printerNotFound;
  PrintFailure? askFailure;
  int closed = 0;

  List<int> get bytes => [for (final chunk in written) ...chunk];

  @override
  Future<void> write(Uint8List bytes) async {
    if (written.length == breakAt) throw PrinterException(breakFailure);
    written.add(bytes);
  }

  @override
  Future<PrinterProblem> problem() async {
    if (askFailure case final failure? when written.isNotEmpty) {
      throw PrinterException(failure);
    }
    return problems.isEmpty ? PrinterProblem.ok : problems.removeAt(0);
  }

  @override
  Future<void> close() async => closed++;
}

/// Draws one small black image, whatever the job.
final class FakeRenderer implements ReceiptRenderer {
  Error? error;
  final List<PaperWidth> papers = [];

  @override
  Future<List<MonoBitmap>> render(PrintJob job, PaperWidth paper) async {
    if (error case final e?) throw e;
    papers.add(paper);
    return [
      MonoBitmap(
        width: 8,
        height: 2,
        bytes: Uint8List(2)..fillRange(0, 2, 255),
      ),
    ];
  }
}
