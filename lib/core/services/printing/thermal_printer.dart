import 'package:dental_warehouse/core/logic/business/printing/esc_pos_encoder.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_connection.dart';
import 'package:dental_warehouse/core/services/printing/receipt_renderer.dart';
import 'package:meta/meta.dart';

/// What every ESC/POS printer does with a job: draw it, connect, check the
/// paper, send, and say what went wrong. A subclass only says how to
/// [connect].
abstract class ThermalPrinter implements InvoicePrinter {
  const new({
    required this.renderer,
    required this.paper,
    required this.openDrawer,
  });

  static const _encoder = EscPosEncoder();

  final ReceiptRenderer renderer;
  final PaperWidth paper;

  /// "فتح درج النقود بعد الطباعة". It opens only when cash was just taken.
  final bool openDrawer;

  /// Opens a line to the printer. Throws a [PrinterException] when it can't.
  @protected
  Future<PrinterConnection> connect();

  @override
  Future<PrintResult> print(PrintJob job) async {
    PrinterConnection? connection;
    var sent = false;
    try {
      // Drawn first, so a printer is never left open and waiting.
      final images = await renderer.render(job, paper);
      final line = connection = await connect();
      if (_failureOf(await line.problem()) case final failure?) {
        return PrintFailed(failure);
      }
      final chunks = _encoder.encode(
        images,
        openDrawer: openDrawer && job.tookCash,
      );
      for (final chunk in chunks) {
        await line.write(chunk);
        sent = true;
      }
      return await _afterSending(line);
    } on PrinterException catch (error) {
      final reason = await _reason(connection);
      return PrintFailed(
        reason ?? (sent ? PrintFailure.interrupted : error.failure),
      );
    } on Object catch (_) {
      return const PrintFailed(PrintFailure.unknown);
    } finally {
      await _close(connection);
    }
  }

  /// The printer took every byte, but may not have printed them all: paper
  /// that ran out, or a cable pulled out, on the last lines.
  Future<PrintResult> _afterSending(PrinterConnection line) async {
    try {
      final failure = _failureOf(await line.problem());
      return failure == null ? const PrintDone() : PrintFailed(failure);
    } on PrinterException catch (error) {
      // Too busy printing to answer a question is no failure.
      return error.failure == PrintFailure.timeout
          ? const PrintDone()
          : const PrintFailed(PrintFailure.interrupted);
    }
  }

  /// After a broken send: the printer may still say that it has no paper.
  Future<PrintFailure?> _reason(PrinterConnection? connection) async {
    try {
      return _failureOf(await connection?.problem());
    } on PrinterException {
      return null;
    }
  }

  static PrintFailure? _failureOf(PrinterProblem? problem) => switch (problem) {
    PrinterProblem.outOfPaper => PrintFailure.outOfPaper,
    PrinterProblem.coverOpen => PrintFailure.coverOpen,
    PrinterProblem.ok || null => null,
  };

  static Future<void> _close(PrinterConnection? connection) async {
    try {
      await connection?.close();
    } on PrinterException {
      // The line is gone already.
    }
  }
}
