import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/receipt_renderer.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Opens the phone's share sheet with a PDF file.
typedef SharePdf = Future<void> Function(Uint8List bytes, String filename);

/// The fallback without a printer: the same receipt image a printer gets,
/// as a one-page PDF that the user shares.
final class PdfSharePrinter implements InvoicePrinter {
  const new({
    required this.renderer,
    required this.paper,
    this.share = _sharePdf,
  });

  /// Its name in get_it, next to the device's own [InvoicePrinter].
  static const instanceName = 'pdf';

  /// The white edge around the receipt, as on the paper roll.
  static const double _margin = 4 * PdfPageFormat.mm;

  /// Thermal heads print 8 dots per mm.
  static const double _dot = PdfPageFormat.mm / 8;

  final ReceiptRenderer renderer;
  final PaperWidth Function() paper;
  final SharePdf share;

  @override
  Future<PrintResult> print(PrintJob job) async {
    try {
      final bytes = await _pdfOf(await renderer.render(job, paper()));
      await share(bytes, '${_nameOf(job)}.pdf');
      return const PrintDone();
    } on Object catch (_) {
      return const PrintFailed(PrintFailure.unknown);
    }
  }

  static String _nameOf(PrintJob job) => switch (job) {
    InvoicePrintJob(:final invoice) => invoice.invoiceNumber,
    PaymentPrintJob() || TestPagePrintJob() => 'receipt',
  };

  /// One page as long as the receipt. The bands are joined into one image,
  /// so no viewer shows a line between them.
  static Future<Uint8List> _pdfOf(List<MonoBitmap> bands) {
    final width = bands.first.width;
    final height = bands.fold(0, (sum, band) => sum + band.height);
    final document = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: PdfPageFormat(
            width * _dot + 2 * _margin,
            height * _dot + 2 * _margin,
            marginAll: _margin,
          ),
          build: (_) => pw.Image(
            pw.RawImage(
              bytes: _rgba(bands, width, height),
              width: width,
              height: height,
            ),
            fit: pw.BoxFit.fill,
            width: width * _dot,
            height: height * _dot,
          ),
        ),
      );
    return document.save();
  }

  static Uint8List _rgba(List<MonoBitmap> bands, int width, int height) {
    // White, then the black dots.
    final rgba = Uint8List(width * height * 4)
      ..fillRange(0, width * height * 4, 255);
    var pixel = 0;
    for (final band in bands) {
      for (var y = 0; y < band.height; y++) {
        for (var x = 0; x < width; x++, pixel += 4) {
          final byte = band.bytes[y * band.bytesPerRow + (x >> 3)];
          if (byte & (0x80 >> (x & 7)) != 0) {
            rgba.fillRange(pixel, pixel + 3, 0);
          }
        }
      }
    }
    return rgba;
  }

  static Future<void> _sharePdf(Uint8List bytes, String filename) =>
      Printing.sharePdf(bytes: bytes, filename: filename);
}
