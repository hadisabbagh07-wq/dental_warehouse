@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/auth_harness.dart';
import '../../../../helpers/customers_app.dart' show settle, workerToken;
import '../../../../helpers/print_fakes.dart';
import '../../../../helpers/printer_settings_app.dart';

Future<void> _chosen(AuthHarness h) async {
  h.usb.plugged.add(counterPrinter);
  await h.printerStore.save(const PrinterSettings(usb: counterPrinter));
}

void main() {
  Future<void> shot(String name) =>
      expectLater(find.byType(App), matchesGoldenFile('$name.png'));

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('settings $theme', (tester) async {
      await pumpSettingsApp(
        tester,
        token: workerToken,
        location: '/settings',
        dark: dark,
      );
      await shot('settings_$theme');
    });

    testWidgets('settings admin $theme', (tester) async {
      await pumpSettingsApp(tester, location: '/settings', dark: dark);
      await shot('settings_admin_$theme');
    });

    testWidgets('printer chosen $theme', (tester) async {
      await pumpSettingsApp(tester, dark: dark, setup: _chosen);
      await shot('printer_chosen_$theme');
    });

    testWidgets('printer chosen worker $theme', (tester) async {
      await pumpSettingsApp(
        tester,
        token: workerToken,
        dark: dark,
        setup: _chosen,
      );
      await shot('printer_chosen_worker_$theme');
    });

    testWidgets('no printer $theme', (tester) async {
      await pumpSettingsApp(tester, dark: dark);
      await shot('printer_none_$theme');
    });

    testWidgets('failed test page $theme', (tester) async {
      final h = await pumpSettingsApp(tester, dark: dark, setup: _chosen);
      h.printer.result = const PrintFailed(PrintFailure.outOfPaper);
      await tester.tap(find.byKey(const Key('printer.test')));
      await settle(tester);
      await shot('printer_failed_$theme');
    });
  }

  testWidgets('printer chosen worker, large text', (tester) async {
    await pumpSettingsApp(
      tester,
      token: workerToken,
      textScale: 1.3,
      setup: _chosen,
    );
    await shot('printer_chosen_worker_scale_1_3');
  });

  testWidgets('no printer, large text', (tester) async {
    await pumpSettingsApp(tester, textScale: 1.3);
    await shot('printer_none_scale_1_3');
  });
}
