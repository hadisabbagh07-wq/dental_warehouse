import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/pdf_share_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/print_fakes.dart';
import '../../../helpers/receipts.dart';

void main() {
  late FakeRenderer renderer;
  late List<(Uint8List, String)> shared;

  setUp(() {
    renderer = FakeRenderer();
    shared = [];
  });

  PdfSharePrinter build({SharePdf? share}) => PdfSharePrinter(
    renderer: renderer,
    paper: () => PaperWidth.mm80,
    share: share ?? (bytes, name) async => shared.add((bytes, name)),
  );

  test('shares the receipt as one page, named after the invoice', () async {
    final job = InvoicePrintJob(
      invoice: receiptInvoice({'invoice_number': 'INV-7'}),
      currency: Currency.syp,
    );
    expect(await build().print(job), const PrintDone());
    final (bytes, name) = shared.single;
    expect(name, 'INV-7.pdf');
    final pdf = latin1.decode(bytes);
    expect(pdf, startsWith('%PDF-'));
    expect(RegExp(r'/Type\s*/Page\b').allMatches(pdf), hasLength(1));
    expect(renderer.papers, [PaperWidth.mm80]);
  });

  test('a job with no invoice still gets a file name', () async {
    await build().print(const TestPagePrintJob());
    expect(shared.single.$2, 'receipt.pdf');
  });

  test(
    'a failure while drawing or sharing is a result, never thrown',
    () async {
      final broken = build(share: (_, _) async => throw StateError('no app'));
      expect(
        await broken.print(const TestPagePrintJob()),
        const PrintFailed(PrintFailure.unknown),
      );
      renderer.error = StateError('drawing');
      expect(
        await build().print(const TestPagePrintJob()),
        const PrintFailed(PrintFailure.unknown),
      );
      expect(shared, isEmpty);
    },
  );
}
