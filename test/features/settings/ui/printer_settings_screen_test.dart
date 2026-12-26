import 'dart:async';

import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/settings/ui/screens/printer_settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/auth_harness.dart';
import '../../../helpers/customers_app.dart'
    show appRouter, settle, workerToken;
import '../../../helpers/print_fakes.dart';
import '../../../helpers/printer_settings_app.dart';
import '../../../helpers/pump_component.dart';

final Finder _test = find.byKey(const Key('printer.test'));

Future<void> _chosen(AuthHarness h) async {
  h.usb.plugged.add(counterPrinter);
  await h.printerStore.save(const PrinterSettings(usb: counterPrinter));
}

void main() {
  testWidgets('an admin opens it from the settings', (tester) async {
    await pumpSettingsApp(tester, location: '/settings');
    await tester.tap(find.text('الطابعة'));
    await settle(tester);
    expect(find.text('طابعة USB (كابل)'), findsOneWidget);
  });

  testWidgets('a worker sees nothing of it, on a set up device too', (
    tester,
  ) async {
    final h = await pumpSettingsApp(
      tester,
      token: workerToken,
      location: '/settings',
      setup: _chosen,
    );
    expect(find.text('مظهر التطبيق'), findsOneWidget);
    expect(find.text('الطابعة'), findsNothing);
    expect(find.text('الطباعة'), findsNothing);

    appRouter(tester).go('/settings/printer');
    await settle(tester);
    expect(find.byType(PrinterSettingsScreen), findsNothing);
    // What the admin saved is untouched.
    expect(h.printerStore.read().usb, counterPrinter);
  });

  testWidgets('no printer: says what to do, then lists one plugged in', (
    tester,
  ) async {
    final h = await pumpSettingsApp(tester);
    expect(find.text('لا توجد طابعة موصولة'), findsOneWidget);
    expect(find.textContaining('محوّل OTG'), findsOneWidget);
    await tester.tap(_test);
    expect(h.printer.jobs, isEmpty);

    h.usb.plugIn(counterPrinter);
    await settle(tester);
    expect(find.text('USB Printing Support'), findsOneWidget);
    expect(find.text('موصولة'), findsOneWidget);

    await tester.tap(find.text('USB Printing Support'));
    await settle(tester);
    expect(h.printerStore.read().usb, counterPrinter);

    await tester.tap(_test);
    await settle(tester);
    expect(h.printer.jobs, hasLength(1));
    expect(find.text('أُرسلت صفحة التجربة إلى الطابعة'), findsOneWidget);
  });

  testWidgets('paper width and cash drawer are kept', (tester) async {
    final h = await pumpSettingsApp(tester, setup: _chosen);
    await tester.tap(find.text('58 مم'));
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(
      h.printerStore.read(),
      const PrinterSettings(
        usb: counterPrinter,
        paper: PaperWidth.mm58,
        openDrawer: true,
      ),
    );
  });

  testWidgets('a printer pulled out stays chosen and says so', (tester) async {
    final h = await pumpSettingsApp(tester, setup: _chosen);
    h.usb.unplug(counterPrinter);
    await settle(tester);
    expect(find.text('غير موصولة الآن'), findsOneWidget);
    expect(h.printerStore.read().usb, counterPrinter);
  });

  testWidgets('while looking for printers a placeholder shows', (tester) async {
    final gate = Completer<void>();
    await pumpSettingsApp(tester, setup: (h) async => h.usb.gate = gate);
    expect(find.text('لا توجد طابعة موصولة'), findsNothing);
    gate.complete();
    await settle(tester);
    expect(find.text('لا توجد طابعة موصولة'), findsOneWidget);
  });

  const messages = {
    PrintFailure.permissionDenied: 'لم يُسمح للتطبيق باستخدام الطابعة',
    PrintFailure.printerNotFound: 'الطابعة غير موصولة',
    PrintFailure.bluetoothOff: 'البلوتوث مغلق',
    PrintFailure.noWifi: 'الهاتف غير متصل بشبكة Wi-Fi',
    PrintFailure.timeout: 'الطابعة لا تستجيب',
    PrintFailure.printerBusy: 'الطابعة مشغولة الآن',
    PrintFailure.outOfPaper: 'انتهى ورق الطابعة',
    PrintFailure.coverOpen: 'غطاء الطابعة مفتوح',
    PrintFailure.interrupted: 'توقفت الطباعة قبل أن تكتمل',
    PrintFailure.unknown: 'تعذرت الطباعة',
  };

  for (final failure in PrintFailure.values) {
    testWidgets('${failure.name}: its own message, and a retry that works', (
      tester,
    ) async {
      final h = await pumpSettingsApp(tester, setup: _chosen);
      h.printer.result = PrintFailed(failure);
      await tester.tap(_test);
      await settle(tester);
      expect(find.textContaining(messages[failure]!), findsOneWidget);

      h.printer.result = const PrintDone();
      await tester.tap(find.text('إعادة المحاولة'));
      await settle(tester);
      expect(find.textContaining(messages[failure]!), findsNothing);
      expect(find.text('أُرسلت صفحة التجربة إلى الطابعة'), findsOneWidget);
      expect(h.printer.jobs, hasLength(2));
    });
  }

  for (final dark in [false, true]) {
    testWidgets('accessible, dark: $dark', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSettingsApp(tester, dark: dark, setup: _chosen);
      await tester.expectAccessible();
      semantics.dispose();
    });
  }
}
