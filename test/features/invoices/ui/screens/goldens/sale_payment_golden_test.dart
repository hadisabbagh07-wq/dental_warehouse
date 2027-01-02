@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/customer_picker_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_sheet_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../../helpers/print_fakes.dart';
import '../../../../../helpers/sale_app.dart';

/// The finalize sheet (full, partial, debt, currency, errors) and the
/// receipt. These images are the PR screenshots. Generate on Linux only:
/// flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Finder button(String label) => find.widgetWithText(AppButton, label);

  /// Scrolls the receipt to its totals (the end of the receipt card).
  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('SAHLI'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// 2 × product 1 and 3 × product 11, for [customer] (none: walk-in),
  /// then the sheet.
  Future<SaleApp> openSheet(
    WidgetTester tester, {
    String token = workerToken,
    bool dark = false,
    int? customer,
    bool lowerFirstPrice = false,
    double textScale = 1,
  }) async {
    final app = await pumpSaleApp(
      tester,
      token: token,
      dark: dark,
      textScale: textScale,
    );
    await seedSale(tester, items: [(1, 2), (11, 3)], customer: customer);
    if (lowerFirstPrice) {
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await settle(tester);
      await tester.enterText(find.byType(EditableText).last, '5600');
      await tester.tap(find.text('اعتماد السعر'));
      await settle(tester);
    }
    await tap(tester, button('حفظ وطباعة'));
    return app;
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('payment full $role $theme', (tester) async {
        await openSheet(tester, token: token, dark: dark);
        await shoot(tester, 'payment_full_${role}_$theme');
      });

      testWidgets('receipt $role $theme', (tester) async {
        await openSheet(tester, token: token, dark: dark, customer: 2);
        await tap(tester, find.text('دين'));
        await tap(tester, button('حفظ كدين وطباعة'));
        await shoot(tester, 'receipt_${role}_$theme');
      });
    }
  }

  testWidgets('receipt on a device with a printer', (tester) async {
    final app = await openSheet(tester);
    await app.harness.printerStore.save(
      const PrinterSettings(usb: counterPrinter),
    );
    await tap(tester, button('حفظ مدفوعة كاملة وطباعة'));
    await shoot(tester, 'receipt_printer_set_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a failed print after the sale $theme', (tester) async {
      final app = await openSheet(tester, dark: dark);
      await app.harness.printerStore.save(
        const PrinterSettings(usb: counterPrinter),
      );
      app.harness.printer.result = const PrintFailed(PrintFailure.outOfPaper);
      await tap(tester, button('حفظ مدفوعة كاملة وطباعة'));
      await shoot(tester, 'receipt_print_failed_$theme');
    });
  }

  testWidgets('"حفظ فقط" with a printer: nothing printed yet', (tester) async {
    final app = await openSheet(tester);
    await app.harness.printerStore.save(
      const PrinterSettings(usb: counterPrinter),
    );
    await tap(tester, find.text('حفظ فقط'));
    await tap(tester, button('حفظ مدفوعة كاملة'));
    await shoot(tester, 'receipt_saved_only_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('two copies, for a delivery $theme', (tester) async {
      await openSheet(tester, dark: dark);
      await tap(tester, find.text('توصيل'));
      await shoot(tester, 'payment_delivery_$theme');
    });
  }

  testWidgets('two copies, large text', (tester) async {
    await openSheet(tester, textScale: 1.3);
    await tap(tester, find.text('توصيل'));
    await shoot(tester, 'payment_delivery_light_text130');
  });

  testWidgets('the second copy failed', (tester) async {
    final app = await openSheet(tester);
    await app.harness.printerStore.save(
      const PrinterSettings(usb: counterPrinter),
    );
    app.harness.printer.next.addAll(const [
      PrintDone(),
      PrintFailed(PrintFailure.outOfPaper),
    ]);
    await tap(tester, find.text('توصيل'));
    await tap(tester, button('حفظ مدفوعة وطباعة نسختين'));
    await shoot(tester, 'receipt_second_copy_failed_light');
  });

  testWidgets('receipt with a lowered price, totals', (tester) async {
    await openSheet(
      tester,
      token: adminToken,
      customer: 2,
      lowerFirstPrice: true,
    );
    await tap(tester, button('حفظ مدفوعة كاملة وطباعة'));
    await scrollToEnd(tester);
    await shoot(tester, 'receipt_totals_admin_light');
  });

  testWidgets('debt on a walk-in sale opens the customer picker', (
    tester,
  ) async {
    await openSheet(tester);
    await tap(tester, find.text('دين'));
    await shoot(tester, 'payment_debt_picker_light');
  });

  testWidgets('debt without a customer (picker closed)', (tester) async {
    await openSheet(tester);
    await tap(tester, find.text('دين'));
    Navigator.of(tester.element(find.byType(CustomerPickerSheetWidget))).pop();
    await settle(tester);
    await shoot(tester, 'payment_debt_no_customer_light');
  });

  testWidgets('debt with a customer and a due date', (tester) async {
    await openSheet(tester, customer: 2);
    await tap(tester, find.text('دين'));
    tester
        .element(find.byType(PaymentSheetWidget))
        .read<SaleCheckoutCubit>()
        .setDueDate(DateTime(2027, 1, 15));
    await settle(tester);
    await shoot(tester, 'payment_debt_light');
  });

  testWidgets('debt receipt prints in USD (debts are in USD)', (tester) async {
    await openSheet(tester, customer: 2);
    await tap(tester, find.text('دين'));
    await tap(tester, button('حفظ كدين وطباعة'));
    await scrollToEnd(tester);
    // "الباقي" right after "المدفوع": the server's remaining, in USD.
    await shoot(tester, 'receipt_debt_light');
  });

  testWidgets('paid in USD by bank transfer', (tester) async {
    await openSheet(tester);
    await tap(tester, find.text('دولار').last);
    await tap(tester, find.text('تحويل بنكي'));
    await shoot(tester, 'payment_usd_light');
  });

  testWidgets('customer picker', (tester) async {
    await openSheet(tester);
    await tap(tester, button('اختيار زبون'));
    await shoot(tester, 'payment_customer_picker_light');
  });

  testWidgets('finalize offline, dark', (tester) async {
    final app = await openSheet(tester, dark: true);
    app.sales.offline = true;
    await tap(tester, button('حفظ مدفوعة كاملة وطباعة'));
    await shoot(tester, 'payment_error_offline_dark');
  });

  testWidgets('receipt opened without its invoice', (tester) async {
    await pumpSaleApp(tester);
    appRouter(tester).go('/invoices/7/receipt');
    await settle(tester);
    await shoot(tester, 'receipt_missing_light');
  });
}
