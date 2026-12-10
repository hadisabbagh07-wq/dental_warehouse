import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../helpers/invoices_app.dart';

// Arabic copy the user sees (app_ar.arb).
const _returnAction = 'إرجاع مواد';
const _confirmReturn = 'تأكيد الإرجاع';
const _correctAction = 'تصحيح طريقة الدفع';
const _saveCorrection = 'حفظ التصحيح';
const _plus = 'زيادة الكمية';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

Future<ScriptedInvoiceReader> _details(
  WidgetTester tester,
  int id, {
  String token = workerToken,
}) => pumpInvoicesApp(
  tester,
  token: token,
  location: '/invoices/$id',
  push: true,
);

void main() {
  group('return flow', () {
    testWidgets('pick, see debt then cash, confirm, receipt, back', (
      tester,
    ) async {
      await _details(tester, 497);
      await _tap(tester, find.text(_returnAction));
      expect(find.text('بيع 2 · يمكن إرجاع 2'), findsOneWidget);
      expect(
        find.text('اختر كمية من مادة واحدة على الأقل لترى ما يُخصم وما يُعاد.'),
        findsOneWidget,
      );
      // Nothing picked: the button does nothing.
      await _tap(tester, find.text(_confirmReturn));
      expect(find.text('ملخص الإرجاع'), findsOneWidget);

      await _tap(tester, find.byTooltip(_plus));
      expect(find.text('يُخصم من دين الفاتورة'), findsOneWidget);
      expect(find.text('270,000 ل.س'), findsOneWidget);
      expect(find.text('يُعاد نقداً للزبون'), findsOneWidget);
      expect(find.text('315,000 ل.س'), findsOneWidget);

      await _tap(tester, find.text(_confirmReturn));
      expect(find.text('إيصال الإرجاع'), findsOneWidget);
      expect(find.text('إرجاع رقم R-000031'), findsOneWidget);
      expect(find.text('عن الفاتورة S-000497'), findsOneWidget);

      await _tap(tester, find.text('تم'));
      expect(find.text('فاتورة S-000497'), findsOneWidget);
      expect(find.text('مرتجعة جزئياً'), findsOneWidget);
      expect(find.text('أُرجع 1 من 2'), findsOneWidget);
    });

    testWidgets('the stepper stops at what is still returnable', (
      tester,
    ) async {
      await _details(tester, 498);
      await _tap(tester, find.text(_returnAction));
      expect(find.text('بيع 4 · يمكن إرجاع 3'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byTooltip(_plus));
        await tester.pump();
      }
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byTooltip(_plus),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(find.bySemanticsLabel('الكمية 3'), findsOneWidget);
    });

    testWidgets('a fully returned invoice offers no return', (tester) async {
      await _details(tester, 499);
      await _tap(tester, find.text(_returnAction));
      await _tap(tester, find.byTooltip(_plus));
      await _tap(tester, find.text(_confirmReturn));
      await _tap(tester, find.text('تم'));
      expect(find.text('مرتجعة'), findsOneWidget);
      expect(find.text(_returnAction), findsNothing);
    });

    testWidgets('offline confirm says so and keeps the picks', (tester) async {
      final reader = await _details(tester, 497);
      await _tap(tester, find.text(_returnAction));
      await _tap(tester, find.byTooltip(_plus));
      reader.inner.offline = true;
      await _tap(tester, find.text(_confirmReturn));
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsWidgets);
      expect(find.text('315,000 ل.س'), findsOneWidget);
      reader.inner.offline = false;
      await _tap(tester, find.text(_confirmReturn));
      expect(find.text('إرجاع رقم R-000031'), findsOneWidget);
    });
  });

  group('payment correction', () {
    testWidgets('reason required, before/after, confirm, then audit', (
      tester,
    ) async {
      await _details(tester, 497, token: adminToken);
      await _tap(tester, find.text(_correctAction));
      expect(find.text('أحمد السيد · المسجّل الآن: جزئي'), findsOneWidget);
      // A later payment is a debt payment, not a correction.
      expect(
        find.text('لتسجيل دفعة من الزبون استخدم تسديد الدين'),
        findsOneWidget,
      );

      await _tap(tester, find.text('نقدي'));
      await _tap(tester, find.text(_saveCorrection));
      expect(
        find.text('اكتب سبب التصحيح. يُحفظ في سجل التعديلات.'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);

      await tester.enterText(find.byType(TextField).last, 'خطأ في الإدخال');
      await settle(tester);
      expect(find.text('دين الفاتورة بعد'), findsOneWidget);

      await _tap(tester, find.text(_saveCorrection));
      expect(find.text('تصحيح طريقة الدفع إلى «نقدي»؟'), findsOneWidget);
      expect(find.textContaining('270,000 ل.س'), findsWidgets);
      await tester.tap(find.text('تصحيح'));
      await settle(tester);

      expect(find.text('فاتورة S-000497'), findsOneWidget);
      expect(find.text('صُحّحت طريقة الدفع'), findsOneWidget);
      await _tap(tester, find.text('سجل التعديلات'));
      expect(find.text('جزئي ← نقدي'), findsOneWidget);
      expect(find.text('السبب: خطأ في الإدخال'), findsOneWidget);
    });

    testWidgets('cancel in the dialog changes nothing', (tester) async {
      final reader = await _details(tester, 497, token: adminToken);
      await _tap(tester, find.text(_correctAction));
      await _tap(tester, find.text('دين'));
      await tester.enterText(find.byType(TextField).last, 'خطأ');
      await settle(tester);
      await _tap(tester, find.text(_saveCorrection));
      await tester.tap(find.text('إلغاء'));
      await settle(tester);
      expect(find.text(_saveCorrection), findsOneWidget);
      final d = await reader.inner.details(const SaleInvoiceId(497));
      expect(d.dataOrNull!.corrected, isFalse);
    });

    testWidgets('the same type again is refused with a reason', (tester) async {
      await _details(tester, 500, token: adminToken);
      await _tap(tester, find.text(_correctAction));
      await tester.enterText(find.byType(TextField).last, 'سبب');
      await settle(tester);
      await _tap(tester, find.text(_saveCorrection));
      expect(
        find.text(
          'هذه طريقة الدفع المسجّلة الآن. اختر طريقة أخرى أو مبلغاً آخر.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a sale without customer cannot become credit', (tester) async {
      await _details(tester, 496, token: adminToken);
      await _tap(tester, find.text(_correctAction));
      await _tap(tester, find.text('دين'));
      expect(
        find.text('هذه فاتورة بلا زبون، فلا يمكن أن يبقى عليها دين.'),
        findsOneWidget,
      );
    });

    testWidgets('a Worker opening the page directly is refused on save', (
      tester,
    ) async {
      await pumpInvoicesApp(
        tester,
        location: '/invoices/497/correct',
        push: true,
      );
      await _tap(tester, find.text('نقدي'));
      await tester.enterText(find.byType(TextField).last, 'سبب');
      await settle(tester);
      await _tap(tester, find.text(_saveCorrection));
      await tester.tap(find.text('تصحيح'));
      await settle(tester);
      expect(find.textContaining('لم يُحفظ التصحيح'), findsOneWidget);
      appRouter(tester).pop();
    });
  });

  testWidgets('audit offline shows retry', (tester) async {
    final reader = await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/497/audit',
      push: true,
      setup: (r) => r.inner.offline = true,
    );
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsWidgets);
    reader.inner.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('لا تعديلات على هذه الفاتورة'), findsOneWidget);
  });
}
