@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../../helpers/invoices_app.dart';

/// Return flow, return receipt, payment correction and its history, light
/// and dark. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> plus(WidgetTester tester, {int times = 1}) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byTooltip('زيادة الكمية'));
      await tester.pump();
    }
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<ScriptedInvoiceReader> open(
    WidgetTester tester,
    String location, {
    String token = workerToken,
    bool dark = false,
  }) => pumpInvoicesApp(
    tester,
    token: token,
    location: location,
    dark: dark,
    push: true,
  );

  testWidgets('return pick, nothing picked', (tester) async {
    await open(tester, '/invoices/497/return');
    await shot(tester, 'return_pick_empty_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    // Partial sale: 270,000 off the debt, 315,000 back in cash.
    testWidgets('return breakdown partial $theme', (tester) async {
      await open(tester, '/invoices/497/return', dark: dark);
      await plus(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await settle(tester);
      await shot(tester, 'return_breakdown_partial_$theme');
    });

    testWidgets('return receipt $theme', (tester) async {
      await open(tester, '/invoices/497', dark: dark);
      await tester.tap(find.text('إرجاع مواد'));
      await settle(tester);
      await plus(tester);
      await tester.tap(find.text('تأكيد الإرجاع'));
      await settle(tester);
      await shot(tester, 'return_receipt_$theme');
    });

    testWidgets('correction $theme', (tester) async {
      await open(
        tester,
        '/invoices/497/correct',
        token: adminToken,
        dark: dark,
      );
      await tester.tap(find.text('دين'));
      await settle(tester);
      await tester.enterText(
        find.byType(TextField).last,
        'سُجّل مبلغ مدفوع بالخطأ: الزبون لم يدفع وقت البيع',
      );
      await settle(tester);
      await shot(tester, 'correction_credit_$theme');
    });

    testWidgets('audit $theme', (tester) async {
      final reader = await pumpInvoicesApp(
        tester,
        token: adminToken,
        dark: dark,
      );
      // Corrected while signed in as Admin, then the history is opened.
      unawaited(
        reader.inner.correctPayment(
          const SaleInvoiceId(497),
          const PaymentPlan.cash(),
          reason: 'خطأ في الإدخال: دفع كامل المبلغ وقت البيع',
          idempotencyKey: 'golden',
        ),
      );
      await settle(tester);
      unawaited(appRouter(tester).push<Object?>('/invoices/497/audit'));
      await settle(tester);
      await shot(tester, 'audit_$theme');
    });
  }

  testWidgets('return breakdown cash sale', (tester) async {
    await open(tester, '/invoices/498/return');
    await plus(tester, times: 2);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await settle(tester);
    await shot(tester, 'return_breakdown_cash_light');
  });

  testWidgets('return breakdown credit sale (USD)', (tester) async {
    await open(tester, '/invoices/499/return');
    await plus(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await settle(tester);
    await shot(tester, 'return_breakdown_credit_light');
  });

  testWidgets('correction reason required', (tester) async {
    await open(tester, '/invoices/497/correct', token: adminToken);
    await tester.tap(find.text('نقدي'));
    await settle(tester);
    await tester.tap(find.text('حفظ التصحيح'));
    await settle(tester);
    await shot(tester, 'correction_reason_required_light');
  });
}
