import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_print/receipt_print_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/print_fakes.dart';
import '../../../helpers/receipts.dart';

void main() {
  late PrinterSettingsStore store;
  late FakePrinter printer;
  late FakePrinter pdf;
  final sale = InvoicePrintJob(invoice: normalSale(), currency: Currency.syp);
  const noPaper = PrintFailed(PrintFailure.outOfPaper);

  setUp(() {
    store = PrinterSettingsStore(FakeCachingServices());
    printer = FakePrinter();
    pdf = FakePrinter();
  });

  Future<void> connect() =>
      store.save(const PrinterSettings(usb: counterPrinter));

  ReceiptPrintCubit build() => ReceiptPrintCubit(store, printer, pdf, sale);
  ReceiptPrintCubit buildTwo() =>
      ReceiptPrintCubit(store, printer, pdf, sale, copies: 2);

  test('knows whether this device has a printer', () async {
    expect(build().state.printerSet, isFalse);
    await connect();
    expect(build().state.printerSet, isTrue);
  });

  blocTest<ReceiptPrintCubit, ReceiptPrintState>(
    'a printer chosen meanwhile is known after a refresh',
    build: build,
    act: (cubit) async {
      await connect();
      cubit.refreshPrinter();
    },
    expect: () => const [ReceiptPrintState(printerSet: true)],
  );

  group('print', () {
    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'without a printer sends nothing',
      build: build,
      act: (cubit) => cubit.print(),
      expect: () => const <ReceiptPrintState>[],
      verify: (_) => expect(printer.jobs, isEmpty),
    );

    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'prints once for two taps',
      setUp: connect,
      build: build,
      act: (cubit) async {
        printer.gate = Completer();
        final first = cubit.print();
        await cubit.print();
        printer.gate!.complete();
        await first;
      },
      expect: () => const [
        ReceiptPrintState(printerSet: true, printing: true),
        ReceiptPrintState(printerSet: true, printed: PrintDone()),
      ],
      verify: (_) => expect(printer.jobs, [sale]),
    );

    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'a failure shows until the next try, which is not a reprint',
      setUp: connect,
      build: build,
      act: (cubit) async {
        printer.result = noPaper;
        await cubit.print();
        printer.result = const PrintDone();
        await cubit.print();
      },
      expect: () => const [
        ReceiptPrintState(printerSet: true, printing: true),
        ReceiptPrintState(printerSet: true, printed: noPaper),
        ReceiptPrintState(printerSet: true, printing: true),
        ReceiptPrintState(printerSet: true, printed: PrintDone()),
      ],
      verify: (_) =>
          expect(printer.jobs.map((j) => j.tookCash), [isTrue, isTrue]),
    );

    test('a second copy never opens the cash drawer again', () async {
      await connect();
      final cubit = build();
      addTearDown(cubit.close);
      await cubit.print();
      await cubit.print();
      expect(printer.jobs.map((j) => j.tookCash), [isTrue, isFalse]);
    });

    test('leaving while it prints is fine', () async {
      await connect();
      final cubit = build();
      printer.gate = Completer();
      final printing = cubit.print();
      await cubit.close();
      printer.gate!.complete();
      await expectLater(printing, completes);
    });
  });

  group('two copies', () {
    const printing = ReceiptPrintState(
      printerSet: true,
      copies: 2,
      printing: true,
    );
    const secondLeft = ReceiptPrintState(
      printerSet: true,
      secondCopyLeft: true,
      printed: noPaper,
    );

    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'print one after the other; only the first opens the drawer',
      setUp: connect,
      build: buildTwo,
      act: (cubit) => cubit.print(),
      expect: () => const [
        printing,
        ReceiptPrintState(printerSet: true, printed: PrintDone()),
      ],
      verify: (_) =>
          expect(printer.jobs.map((j) => j.tookCash), [isTrue, isFalse]),
    );

    test('the second waits until the first is done', () async {
      await connect();
      final cubit = buildTwo();
      addTearDown(cubit.close);
      printer.gate = Completer();
      final done = cubit.print();
      await Future<void>.delayed(Duration.zero);
      expect(printer.jobs, hasLength(1));
      printer.gate!.complete();
      await done;
      expect(printer.jobs, hasLength(2));
    });

    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'the first fails: the second is not tried, and a retry prints both',
      setUp: () async {
        await connect();
        printer.next.add(noPaper);
      },
      build: buildTwo,
      act: (cubit) async {
        await cubit.print();
        expect(printer.jobs, hasLength(1));
        await cubit.print();
      },
      expect: () => const [
        printing,
        ReceiptPrintState(printerSet: true, copies: 2, printed: noPaper),
        printing,
        ReceiptPrintState(printerSet: true, printed: PrintDone()),
      ],
      verify: (_) => expect(printer.jobs.map((j) => j.tookCash), [
        isTrue,
        isTrue,
        isFalse,
      ]),
    );

    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'the second fails, twice: only the second is printed again',
      setUp: () async {
        await connect();
        printer.next.addAll(const [PrintDone(), noPaper, noPaper]);
      },
      build: buildTwo,
      act: (cubit) async {
        await cubit.print();
        await cubit.print();
        await cubit.print();
      },
      expect: () => const [
        printing,
        secondLeft,
        ReceiptPrintState(
          printerSet: true,
          secondCopyLeft: true,
          printing: true,
        ),
        secondLeft,
        ReceiptPrintState(
          printerSet: true,
          secondCopyLeft: true,
          printing: true,
        ),
        ReceiptPrintState(printerSet: true, printed: PrintDone()),
      ],
      verify: (_) => expect(printer.jobs.map((j) => j.tookCash), [
        isTrue,
        isFalse,
        isFalse,
        isFalse,
      ]),
    );

    test('leaving after the first still prints the second', () async {
      await connect();
      final cubit = buildTwo();
      printer.gate = Completer();
      final printing = cubit.print();
      await cubit.close();
      printer.gate!.complete();
      await printing;
      expect(printer.jobs, hasLength(2));
    });
  });

  group('share', () {
    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'shares once for two taps',
      build: build,
      act: (cubit) async {
        pdf.gate = Completer();
        final first = cubit.share();
        await cubit.share();
        pdf.gate!.complete();
        await first;
      },
      expect: () => const [
        ReceiptPrintState(printerSet: false, sharing: true),
        ReceiptPrintState(printerSet: false),
      ],
      verify: (_) {
        expect(pdf.jobs, [sale]);
        expect(printer.jobs, isEmpty);
      },
    );

    blocTest<ReceiptPrintCubit, ReceiptPrintState>(
      'a failure shows until the next try',
      build: build,
      act: (cubit) async {
        pdf.result = const PrintFailed(PrintFailure.unknown);
        await cubit.share();
        pdf.result = const PrintDone();
        await cubit.share();
      },
      expect: () => const [
        ReceiptPrintState(printerSet: false, sharing: true),
        ReceiptPrintState(printerSet: false, shareFailed: true),
        ReceiptPrintState(printerSet: false, sharing: true),
        ReceiptPrintState(printerSet: false),
      ],
    );
  });
}
