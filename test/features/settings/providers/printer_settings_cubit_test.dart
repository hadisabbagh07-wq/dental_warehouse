import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/settings/providers/printer_settings/printer_settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/print_fakes.dart';

void main() {
  late PrinterSettingsStore store;
  late FakeUsbPort port;
  late FakePrinter printer;

  setUp(() {
    store = PrinterSettingsStore(FakeCachingServices());
    port = FakeUsbPort();
    printer = FakePrinter();
  });

  PrinterSettingsCubit build() => PrinterSettingsCubit(store, port, printer);
  const none = PrinterSettings();
  const chosen = PrinterSettings(usb: counterPrinter);

  blocTest<PrinterSettingsCubit, PrinterSettingsState>(
    'looks for printers, and again when a cable goes in or out',
    build: build,
    act: (cubit) async {
      await cubit.refresh();
      port.plugIn(counterPrinter);
      await pumpEventQueue();
      port.unplug(counterPrinter);
      await pumpEventQueue();
    },
    expect: () => const [
      PrinterSettingsState(settings: none, printers: []),
      PrinterSettingsState(settings: none, printers: [counterPrinter]),
      PrinterSettingsState(settings: none, printers: []),
    ],
  );

  blocTest<PrinterSettingsCubit, PrinterSettingsState>(
    'every choice is saved at once',
    build: build,
    act: (cubit) async {
      await cubit.choose(counterPrinter);
      await cubit.setPaper(PaperWidth.mm58);
      await cubit.setOpenDrawer(on: true);
    },
    skip: 2,
    expect: () => const [
      PrinterSettingsState(
        settings: PrinterSettings(
          usb: counterPrinter,
          paper: PaperWidth.mm58,
          openDrawer: true,
        ),
      ),
    ],
    verify: (cubit) => expect(store.read(), cubit.state.settings),
  );

  blocTest<PrinterSettingsCubit, PrinterSettingsState>(
    'prints a test page, once for two taps',
    build: build,
    seed: () => const PrinterSettingsState(settings: chosen),
    act: (cubit) async {
      printer.gate = Completer();
      final first = cubit.printTestPage();
      await cubit.printTestPage();
      printer.gate!.complete();
      await first;
    },
    expect: () => const [
      PrinterSettingsState(settings: chosen, printing: true),
      PrinterSettingsState(settings: chosen, result: PrintDone()),
    ],
    verify: (_) => expect(printer.jobs.single, isA<TestPagePrintJob>()),
  );

  blocTest<PrinterSettingsCubit, PrinterSettingsState>(
    'a failure shows until the next try or another choice',
    build: build,
    seed: () => const PrinterSettingsState(settings: chosen),
    setUp: () =>
        printer.result = const PrintFailed(PrintFailure.permissionDenied),
    act: (cubit) async {
      await cubit.printTestPage();
      await cubit.setPaper(PaperWidth.mm58);
    },
    expect: () => [
      const PrinterSettingsState(settings: chosen, printing: true),
      const PrinterSettingsState(
        settings: chosen,
        result: PrintFailed(PrintFailure.permissionDenied),
      ),
      PrinterSettingsState(settings: chosen.copyWith(paper: PaperWidth.mm58)),
    ],
  );

  test('lists the chosen printer also when it is unplugged', () {
    const state = PrinterSettingsState(settings: chosen, printers: []);
    expect(state.listed, [counterPrinter]);
    expect(state.isConnected(counterPrinter), isFalse);
    expect(state.copyWith(printers: [counterPrinter]).listed, [counterPrinter]);
  });

  test('stops watching the USB port when closed', () async {
    final cubit = build();
    expect(port.isWatched, isTrue);
    await cubit.close();
    expect(port.isWatched, isFalse);
  });
}
