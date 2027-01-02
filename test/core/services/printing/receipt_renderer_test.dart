import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/receipt_renderer.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/print_job_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/receipts.dart';

int _dots(MonoBitmap image) {
  var count = 0;
  for (final byte in image.bytes) {
    for (var bit = byte; bit != 0; bit &= bit - 1) {
      count++;
    }
  }
  return count;
}

void main() {
  final renderer = WidgetReceiptRenderer(
    receiptOf: (job) => ReceiptPaperWidget(
      framed: false,
      child: PrintJobReceiptWidget(job: job),
    ),
  );
  final sale = InvoicePrintJob(
    invoice: receiptInvoice(),
    currency: Currency.syp,
  );

  Future<List<MonoBitmap>> render(
    WidgetTester tester,
    PrintJob job, [
    PaperWidth paper = PaperWidth.mm80,
  ]) async => (await tester.runAsync(() => renderer.render(job, paper)))!;

  int height(List<MonoBitmap> images) =>
      images.fold(0, (sum, image) => sum + image.height);

  for (final paper in PaperWidth.values) {
    testWidgets('$paper: images are as wide as the paper, with text', (
      tester,
    ) async {
      final images = await render(tester, sale, paper);
      expect(images, isNotEmpty);
      for (final image in images) {
        expect(image.width, paper.dots);
      }
      final black = images.fold(0, (sum, image) => sum + _dots(image));
      final share = black / (paper.dots * height(images));
      expect(share, inExclusiveRange(0.01, 0.3));
    });
  }

  testWidgets('a long invoice comes in several images, none too tall', (
    tester,
  ) async {
    final images = await render(
      tester,
      InvoicePrintJob(invoice: longInvoice(80), currency: Currency.syp),
    );
    expect(images.length, greaterThan(3));
    expect(images.every((image) => image.height <= 1024), isTrue);
    expect(images.last.height, greaterThan(0));
    expect(_dots(images.last), greaterThan(0));
  });

  testWidgets('every job prints something', (tester) async {
    for (final job in [
      PaymentPrintJob(payment: receiptPayment(), invoice: receiptInvoice()),
      const TestPagePrintJob(),
    ]) {
      expect(_dots((await render(tester, job)).first), greaterThan(1000));
    }
  });

  testWidgets('the second copy is the same image', (tester) async {
    final first = await render(tester, sale);
    final second = await render(tester, sale.asReprint());
    expect(second.map((i) => i.bytes), first.map((i) => i.bytes));
  });

  testWidgets('a five-line sale fits on 12 cm of paper', (tester) async {
    final images = await render(
      tester,
      InvoicePrintJob(invoice: normalSale(), currency: Currency.syp),
    );
    // 8 dots per mm.
    expect(height(images), lessThan(12 * 80));
    expect(images.first.width, 576);
  });

  testWidgets("the phone's text size and theme change nothing", (tester) async {
    final before = await render(tester, sale);
    tester.platformDispatcher
      ..textScaleFactorTestValue = 2
      ..platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final after = await render(tester, sale);
    expect(after.map((i) => i.bytes), before.map((i) => i.bytes));
  });

  testWidgets('the screen on show is left alone', (tester) async {
    await tester.pumpWidget(
      const Directionality(textDirection: TextDirection.rtl, child: Text('أ')),
    );
    await render(tester, sale);
    await tester.pump();
    expect(find.text('أ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
