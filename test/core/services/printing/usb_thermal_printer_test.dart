import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_thermal_printer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/print_fakes.dart';
import '../../../helpers/receipts.dart';

const _drawerPulse = [0x1B, 0x70, 0, 25, 250];

void main() {
  late FakeUsbPort port;
  late FakeRenderer renderer;
  FakeConnectionToPrinter line() => port.connection;

  setUp(() {
    port = FakeUsbPort()..plugged.add(counterPrinter);
    renderer = FakeRenderer();
  });

  Future<PrintResult> print({
    PrintJob job = const TestPagePrintJob(),
    bool openDrawer = false,
    PaperWidth paper = PaperWidth.mm80,
  }) => UsbThermalPrinter(
    port: port,
    printer: counterPrinter,
    renderer: renderer,
    paper: paper,
    openDrawer: openDrawer,
  ).print(job);

  void expectFailure(PrintResult result, PrintFailure failure) =>
      expect(result, PrintFailed(failure));

  test('sends the drawn receipt, cuts and closes', () async {
    expect(await print(paper: PaperWidth.mm58), const PrintDone());
    expect(renderer.papers, [PaperWidth.mm58]);
    expect(line().written.first, [0x1B, 0x40]);
    expect(line().bytes, containsAllInOrder([0x1D, 0x76, 0x30, 255, 255]));
    expect(line().written.last, [0x1B, 0x64, 3, 0x1D, 0x56, 65, 0]);
    expect(line().closed, 1);
  });

  group('cash drawer', () {
    final cash = InvoicePrintJob(
      invoice: receiptInvoice(),
      currency: Currency.syp,
    );
    final reprint = InvoicePrintJob(
      invoice: receiptInvoice(),
      currency: Currency.syp,
      isReprint: true,
    );

    test('opens after a cash sale when the option is on', () async {
      expect(cash.tookCash, isTrue);
      await print(job: cash, openDrawer: true);
      expect(line().written.last, _drawerPulse);
    });

    test('stays shut when off, on a reprint and on a test page', () async {
      await print(job: cash);
      await print(job: reprint, openDrawer: true);
      await print(openDrawer: true);
      expect(line().written, isNot(contains(_drawerPulse)));
    });
  });

  group('failures', () {
    for (final failure in [
      PrintFailure.permissionDenied,
      PrintFailure.printerNotFound,
      PrintFailure.printerBusy,
    ]) {
      test('opening: ${failure.name}', () async {
        port.openFailure = failure;
        expectFailure(await print(), failure);
        expect(line().written, isEmpty);
      });
    }

    test('no paper or an open cover: nothing is sent', () async {
      line().problems.add(PrinterProblem.outOfPaper);
      expectFailure(await print(), PrintFailure.outOfPaper);
      line().problems.add(PrinterProblem.coverOpen);
      expectFailure(await print(), PrintFailure.coverOpen);
      expect(line().written, isEmpty);
      expect(line().closed, 2);
    });

    test('no answer from the start is a timeout', () async {
      line()
        ..breakAt = 0
        ..breakFailure = PrintFailure.timeout;
      expectFailure(await print(), PrintFailure.timeout);
      expect(line().closed, 1);
    });

    test('broken half way: interrupted', () async {
      line().breakAt = 1;
      expectFailure(await print(), PrintFailure.interrupted);
      expect(line().closed, 1);
    });

    test('broken half way, and the printer says why: no paper', () async {
      line()
        ..breakAt = 1
        ..breakFailure = PrintFailure.timeout
        ..problems.addAll([PrinterProblem.ok, PrinterProblem.outOfPaper]);
      expectFailure(await print(), PrintFailure.outOfPaper);
    });

    test('paper that ran out on the last lines', () async {
      line().problems.addAll([PrinterProblem.ok, PrinterProblem.outOfPaper]);
      expectFailure(await print(), PrintFailure.outOfPaper);
    });

    test('cable pulled out on the last lines: interrupted', () async {
      line().askFailure = PrintFailure.printerNotFound;
      expectFailure(await print(), PrintFailure.interrupted);
    });

    test('too busy printing to answer at the end is no failure', () async {
      line().askFailure = PrintFailure.timeout;
      expect(await print(), const PrintDone());
    });

    test('a receipt that cannot be drawn never opens the printer', () async {
      renderer.error = StateError('no picture');
      expectFailure(await print(), PrintFailure.unknown);
      expect(line().closed, 0);
    });
  });
}
