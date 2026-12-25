import 'dart:async';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/device_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/print_fakes.dart';

void main() {
  group('PrinterSettingsStore', () {
    test('starts with no printer, 80 mm paper and the drawer shut', () {
      final settings = PrinterSettingsStore(FakeCachingServices()).read();
      expect(settings.usb, isNull);
      expect(settings.paper, PaperWidth.mm80);
      expect(settings.openDrawer, isFalse);
    });

    test('remembers every choice on this device', () async {
      final cache = FakeCachingServices();
      const settings = PrinterSettings(
        usb: counterPrinter,
        paper: PaperWidth.mm58,
        openDrawer: true,
      );
      await PrinterSettingsStore(cache).save(settings);
      final read = PrinterSettingsStore(cache).read();
      expect(read, settings);
      expect(read.usb!.name, counterPrinter.name);
    });

    for (final stored in [
      'not json',
      '[]',
      '{"usb":{"vendor_id":"x"},"paper":"mm99","open_drawer":"yes"}',
    ]) {
      test('unreadable settings fall back to the defaults: $stored', () {
        final cache = FakeCachingServices({KKeys.printerSettings: stored});
        expect(PrinterSettingsStore(cache).read(), const PrinterSettings());
      });
    }
  });

  group('DevicePrinter', () {
    late PrinterSettingsStore store;
    late FakePrinter usb;
    late DevicePrinter printer;

    setUp(() {
      store = PrinterSettingsStore(FakeCachingServices());
      usb = FakePrinter();
      printer = DevicePrinter(
        store,
        (settings) => settings.usb == null ? null : usb,
      );
    });

    test('no printer chosen: not found', () async {
      expect(
        await printer.print(const TestPagePrintJob()),
        const PrintFailed(PrintFailure.printerNotFound),
      );
    });

    test('follows the settings without a restart', () async {
      await store.save(const PrinterSettings(usb: counterPrinter));
      expect(await printer.print(const TestPagePrintJob()), const PrintDone());
    });

    test('one print at a time', () async {
      await store.save(const PrinterSettings(usb: counterPrinter));
      usb.gate = Completer();
      final first = printer.print(const TestPagePrintJob());
      expect(
        await printer.print(const TestPagePrintJob()),
        const PrintFailed(PrintFailure.printerBusy),
      );
      usb.gate!.complete();
      expect(await first, const PrintDone());
      expect(usb.jobs, hasLength(1));
      expect(await printer.print(const TestPagePrintJob()), const PrintDone());
    });
  });
}
