@Tags(['golden'])
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/receipt_renderer.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/print_job_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../helpers/pump_component.dart';
import '../../../../../helpers/receipts.dart';

/// Every kind of receipt: on screen at text scale 1.0 and 1.3, and as the
/// black and white dots the printer gets. A receipt is always light.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  PrintJob sale(InvoiceModel invoice, [Currency currency = Currency.syp]) =>
      InvoicePrintJob(invoice: invoice, currency: currency);

  final jobs = <String, PrintJob>{
    'sale': sale(normalSale()),
    'long': sale(longInvoice(25)),
    'debt': sale(debtInvoice(), Currency.usd),
    'return': sale(reissuedInvoice()),
    'walk_in': sale(normalSale({'customer': null, 'notes': 'تسليم بكرا'})),
    'usd': sale(normalSale(), Currency.usd),
    'payment': PaymentPrintJob(
      payment: receiptPayment(),
      invoice: debtInvoice(),
    ),
    'units': sale(unitsSale()),
    'test_page': const TestPagePrintJob(),
  };

  for (final name in ['sale', 'long', 'debt', 'return', 'payment', 'units']) {
    final job = jobs[name]!;
    for (final (suffix, scale) in [('', 1.0), ('_large_text', 1.3)]) {
      testWidgets('$name on screen at $scale', (tester) async {
        await tester.pumpComponent(
          ReceiptPaperWidget(child: PrintJobReceiptWidget(job: job)),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(ReceiptPaperWidget),
          matchesGoldenFile('receipt_paper_$name$suffix.png'),
        );
      });
    }
  }

  for (final MapEntry(key: name, value: job) in jobs.entries) {
    for (final paper in PaperWidth.values) {
      testWidgets('$name as printed on ${paper.name}', (tester) async {
        final renderer = WidgetReceiptRenderer(
          receiptOf: (job) => ReceiptPaperWidget(
            framed: false,
            child: PrintJobReceiptWidget(job: job),
          ),
        );
        final image = (await tester.runAsync(
          () => renderer.render(job, paper).then(_toImage),
        ))!;
        addTearDown(image.dispose);
        await expectLater(
          image,
          matchesGoldenFile('receipt_printed_${name}_${paper.name}.png'),
        );
      });
    }
  }
}

/// The dots of [images], one under the other, as a black and white picture.
Future<ui.Image> _toImage(List<MonoBitmap> images) {
  final bitmap = MonoBitmap(
    width: images.first.width,
    height: images.fold(0, (sum, image) => sum + image.height),
    bytes: Uint8List.fromList([for (final i in images) ...i.bytes]),
  );
  final rgba = Uint8List(bitmap.width * bitmap.height * 4);
  for (var y = 0; y < bitmap.height; y++) {
    for (var x = 0; x < bitmap.width; x++) {
      final byte = bitmap.bytes[y * bitmap.bytesPerRow + x ~/ 8];
      final black = byte & (0x80 >> (x % 8)) != 0;
      final at = (y * bitmap.width + x) * 4;
      rgba.fillRange(at, at + 3, black ? 0 : 255);
      rgba[at + 3] = 255;
    }
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    bitmap.width,
    bitmap.height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}
