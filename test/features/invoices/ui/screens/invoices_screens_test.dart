import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_row_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../helpers/invoices_app.dart';

// Arabic copy the user sees (app_ar.arb).
const _retry = 'إعادة المحاولة';
const _offline = 'لا يوجد اتصال بالإنترنت';
const _returnAction = 'إرجاع مواد';
const _correctAction = 'تصحيح طريقة الدفع';
const _auditAction = 'سجل التعديلات';
const _laila = 'د. ليلى حداد';

List<String> _rows(WidgetTester tester) => [
  for (final r in tester.widgetList<InvoiceRowWidget>(
    find.byType(InvoiceRowWidget),
  ))
    r.invoice.number,
];

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await settle(tester);
}

void main() {
  group('invoices list', () {
    testWidgets("today's sales by default, with badges", (tester) async {
      final reader = await pumpInvoicesApp(tester);
      expect(_rows(tester), ['S-000500', 'S-000499']);
      expect(reader.lists.last.day, DateTime(2026, 12, 9));
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('زبون نقدي'), findsOneWidget);
      expect(find.text(_laila), findsOneWidget);
      expect(find.text('885,000 ل.س'), findsOneWidget);
      // Chip labels plus the row badges.
      expect(find.text('دين'), findsNWidgets(2));
    });

    testWidgets('D8: a search covers every date and shows dates', (
      tester,
    ) async {
      final reader = await pumpInvoicesApp(tester);
      await _search(tester, 'ليلى');
      expect(_rows(tester), ['S-000499', 'S-000495']);
      expect(reader.lists.last.searchesAllDates, isTrue);
      expect(find.text('البحث يشمل كل التواريخ'), findsOneWidget);
      expect(find.text('اليوم'), findsNothing);
      expect(find.textContaining('2026/11/27'), findsOneWidget);
    });

    testWidgets('no search results: clear the search', (tester) async {
      await pumpInvoicesApp(tester);
      await _search(tester, 'S-999');
      expect(find.text('لا نتائج لـ «S-999»'), findsOneWidget);
      await tester.tap(find.text('مسح البحث'));
      await settle(tester);
      expect(_rows(tester), ['S-000500', 'S-000499']);
    });

    testWidgets('chips filter; filters that hide all can be cleared', (
      tester,
    ) async {
      await pumpInvoicesApp(tester);
      await tester.tap(find.text('نقدي').first);
      await settle(tester);
      expect(_rows(tester), ['S-000500']);
      await tester.ensureVisible(find.text('مرتجعة جزئياً'));
      await tester.pump();
      await tester.tap(find.text('مرتجعة جزئياً'));
      await settle(tester);
      expect(find.text('لا فواتير بهذه الفلاتر'), findsOneWidget);
      await tester.tap(find.text('مسح الفلاتر'));
      await settle(tester);
      expect(_rows(tester), ['S-000500', 'S-000499']);
    });

    testWidgets('the day chip opens a date picker; another day loads', (
      tester,
    ) async {
      await pumpInvoicesApp(tester);
      await tester.tap(find.text('اليوم'));
      await settle(tester);
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('8'));
      await tester.pump();
      final ok = MaterialLocalizations.of(
        tester.element(find.byType(DatePickerDialog)),
      ).okButtonLabel;
      await tester.tap(find.text(ok));
      await settle(tester);
      expect(find.text('أمس'), findsOneWidget);
      expect(_rows(tester), ['S-000498', 'S-000497']);
    });

    testWidgets('a day without sales says so and offers today', (tester) async {
      await pumpInvoicesApp(tester);
      await tester.tap(find.text('اليوم'));
      await settle(tester);
      await tester.tap(find.text('2'));
      await tester.pump();
      await tester.tap(
        find.text(
          MaterialLocalizations.of(
            tester.element(find.byType(DatePickerDialog)),
          ).okButtonLabel,
        ),
      );
      await settle(tester);
      expect(find.text('لا فواتير في 2026/12/02'), findsOneWidget);
      await tester.tap(find.text('اليوم'));
      await settle(tester);
      expect(_rows(tester), ['S-000500', 'S-000499']);
    });

    testWidgets('no sales today: the empty state offers a new sale', (
      tester,
    ) async {
      await pumpInvoicesApp(tester, setup: (r) => r.empty = true);
      expect(find.text('لا فواتير اليوم بعد'), findsOneWidget);
      await tester.tap(find.text('فاتورة مبيع جديدة').last);
      await settle(tester);
      expect(find.text('الفاتورة فارغة'), findsOneWidget);
    });

    testWidgets('error with retry; offline state', (tester) async {
      final reader = await pumpInvoicesApp(
        tester,
        setup: (r) =>
            r.failure = const ApiError(ApiErrorType.server, statusCode: 500),
      );
      expect(find.text('تعذّر تحميل الفواتير'), findsOneWidget);
      reader.failure = const ApiError(ApiErrorType.network);
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.text(_offline), findsWidgets);
      reader.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(_rows(tester), ['S-000500', 'S-000499']);
    });

    testWidgets('a row opens the invoice', (tester) async {
      await pumpInvoicesApp(tester);
      await tester.tap(find.text(_laila));
      await settle(tester);
      expect(find.text('فاتورة S-000499'), findsOneWidget);
    });
  });

  group('invoice details', () {
    Future<void> open(
      WidgetTester tester,
      int id, {
      String token = workerToken,
    }) => pumpInvoicesApp(
      tester,
      token: token,
      location: '/invoices/$id',
      push: true,
    );

    testWidgets('a Worker sees the remaining amount and may return (D8)', (
      tester,
    ) async {
      await open(tester, 497);
      expect(find.text('فاتورة S-000497'), findsOneWidget);
      expect(find.text('أحمد السيد'), findsOneWidget);
      expect(find.text('الباقي على الفاتورة'), findsOneWidget);
      expect(find.text('270,000 ل.س'), findsOneWidget);
      expect(find.text('900,000 ل.س'), findsOneWidget);
      expect(find.text(_returnAction), findsOneWidget);
      expect(find.text(_correctAction), findsNothing);
      expect(find.text(_auditAction), findsNothing);
    });

    testWidgets('an Admin may also correct the payment', (tester) async {
      await open(tester, 497, token: adminToken);
      expect(find.text(_returnAction), findsOneWidget);
      expect(find.text(_correctAction), findsOneWidget);
    });

    testWidgets('returns: lines say what came back; no correction', (
      tester,
    ) async {
      await open(tester, 498, token: adminToken);
      expect(find.text('مرتجعة جزئياً'), findsOneWidget);
      expect(find.text('أُرجع 1 من 4'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('R-000030'), 200);
      expect(find.text('المرتجعات (1)'), findsOneWidget);
      expect(find.text(_correctAction), findsNothing);
      expect(find.text(_returnAction), findsOneWidget);
    });

    testWidgets('an overridden line shows "سعر معدّل" and the original', (
      tester,
    ) async {
      await open(tester, 500);
      expect(find.text('سعر معدّل'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('السعر الأصلي')), findsOneWidget);
    });

    testWidgets('the return button opens the return page, then reloads', (
      tester,
    ) async {
      final reader = await pumpInvoicesApp(
        tester,
        location: '/invoices/497',
        push: true,
      );
      await tester.tap(find.text(_returnAction));
      await settle(tester);
      expect(find.text('هذه الشاشة قيد الإنجاز.'), findsOneWidget);
      final before = reader.detailReads;
      appRouter(tester).pop();
      await settle(tester);
      expect(find.text('فاتورة S-000497'), findsOneWidget);
      expect(reader.detailReads, before + 1, reason: 'reloaded');
    });

    testWidgets('not found offers the way back', (tester) async {
      await open(tester, 9999);
      expect(find.text('هذه الفاتورة غير موجودة'), findsOneWidget);
      await tester.tap(find.text('العودة إلى الفواتير'));
      await settle(tester);
      expect(find.text('S-000500'), findsOneWidget);
    });

    testWidgets('offline with retry', (tester) async {
      final reader = await pumpInvoicesApp(
        tester,
        location: '/invoices/500',
        push: true,
        setup: (r) => r.failure = const ApiError(ApiErrorType.network),
      );
      expect(find.text(_offline), findsWidgets);
      reader.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.text('فاتورة S-000500'), findsOneWidget);
    });
  });
}
