import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_share/receipt_share_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/print_fakes.dart';

void main() {
  late PrinterSettingsStore store;
  late FakePrinter pdf;
  const job = TestPagePrintJob();

  setUp(() {
    store = PrinterSettingsStore(FakeCachingServices());
    pdf = FakePrinter();
  });

  ReceiptShareCubit build() => ReceiptShareCubit(store, pdf);

  test('knows whether this device has a printer', () async {
    expect(build().state.printerSet, isFalse);
    await store.save(const PrinterSettings(usb: counterPrinter));
    expect(build().state.printerSet, isTrue);
  });

  blocTest<ReceiptShareCubit, ReceiptShareState>(
    'a printer chosen meanwhile is known after a refresh',
    build: build,
    act: (cubit) async {
      await store.save(const PrinterSettings(usb: counterPrinter));
      cubit.refreshPrinter();
    },
    expect: () => const [ReceiptShareState(printerSet: true)],
  );

  blocTest<ReceiptShareCubit, ReceiptShareState>(
    'shares once for two taps',
    build: build,
    act: (cubit) async {
      pdf.gate = Completer();
      final first = cubit.share(job);
      await cubit.share(job);
      pdf.gate!.complete();
      await first;
    },
    expect: () => const [
      ReceiptShareState(printerSet: false, sharing: true),
      ReceiptShareState(printerSet: false),
    ],
    verify: (_) => expect(pdf.jobs, [job]),
  );

  blocTest<ReceiptShareCubit, ReceiptShareState>(
    'a failure shows until the next try',
    build: build,
    act: (cubit) async {
      pdf.result = const PrintFailed(PrintFailure.unknown);
      await cubit.share(job);
      pdf.result = const PrintDone();
      await cubit.share(job);
    },
    expect: () => const [
      ReceiptShareState(printerSet: false, sharing: true),
      ReceiptShareState(printerSet: false, failed: true),
      ReceiptShareState(printerSet: false, sharing: true),
      ReceiptShareState(printerSet: false),
    ],
  );
}
