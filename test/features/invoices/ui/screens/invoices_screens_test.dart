import 'package:dental_warehouse/core/components/bottom_pill_nav.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/invoices_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle;
import '../../../../helpers/invoices_app.dart';

// Arabic copy the user sees (app_ar.arb).
const _retry = 'إعادة المحاولة';
const _offline = 'لا يوجد اتصال بالإنترنت';
const _foreign = 'هذه الفاتورة لبائع آخر';
const _laila = 'د. ليلى حداد';

/// Every invoice the list holds (rows below the fold are not built).
List<int> _rows(WidgetTester tester) {
  final screen = find.byType(InvoicesScreen);
  if (screen.evaluate().isEmpty) return const [];
  return switch (tester
      .element(
        find.descendant(of: screen, matching: find.byType(Scaffold)).first,
      )
      .read<InvoicesListCubit>()
      .state) {
    InvoicesListSuccess(:final invoices) => [for (final i in invoices) i.id],
    _ => const [],
  };
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await settle(tester);
}

void main() {
  group('invoices list', () {
    testWidgets('a worker sees only their own invoices, newest first', (
      tester,
    ) async {
      final reader = await pumpInvoicesApp(tester);
      expect(_rows(tester), [502, 500, 498, 496, 495, 494]);
      expect(reader.queries.single.search, isNull);
      expect(reader.queries.single.dateFrom, isNull);
      expect(find.text('كل التواريخ'), findsOneWidget);
      expect(find.text('زبون نقدي'), findsOneWidget);
      // Payment and status badges; no seller line for a worker.
      expect(find.text('مدفوعة'), findsWidgets);
      expect(find.text('غير مدفوعة'), findsOneWidget);
      expect(find.text('متأخرة'), findsOneWidget);
      expect(find.textContaining('البائع'), findsNothing);
    });

    testWidgets('an admin sees every seller, with the seller', (tester) async {
      await pumpInvoicesApp(tester, token: adminToken);
      expect(_rows(tester).take(3), [502, 501, 500]);
      expect(find.text('البائع: لين (وركر)'), findsWidgets);
      expect(find.text('البائع: سامر الخطيب'), findsWidgets);
    });

    for (final gestureBar in [0.0, 34.0]) {
      testWidgets('the last invoice scrolls fully above the bottom nav '
          '(gesture bar $gestureBar)', (tester) async {
        final ratio = tester.view.devicePixelRatio;
        tester.view.padding = FakeViewPadding(bottom: gestureBar * ratio);
        addTearDown(tester.view.reset);
        await pumpInvoicesApp(tester, token: adminToken);
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
        await settle(tester);
        final nav = tester.getRect(find.byType(BottomPillNav));
        final last = tester.getRect(find.byType(InvoiceRowWidget).last);
        expect(last.bottom, lessThanOrEqualTo(nav.top));
      });
    }

    testWidgets('search by customer name', (tester) async {
      final reader = await pumpInvoicesApp(tester);
      await _search(tester, 'ليلى');
      expect(reader.queries.last.search, 'ليلى');
      expect(_rows(tester), [500, 495, 494]);
      expect(find.text(_laila), findsNWidgets(3));
    });

    testWidgets('search by invoice number', (tester) async {
      await pumpInvoicesApp(tester);
      await _search(tester, 'INV-202612-00498');
      expect(_rows(tester), [498]);
    });

    testWidgets("another worker's invoice number says why", (tester) async {
      await pumpInvoicesApp(tester);
      await _search(tester, 'INV-202612-00497');
      expect(_rows(tester), isEmpty);
      expect(find.text(_foreign), findsOneWidget);
      await tester.tap(find.text('مسح البحث'));
      await settle(tester);
      expect(_rows(tester), hasLength(6));
    });

    testWidgets('no search results: clear the search', (tester) async {
      await pumpInvoicesApp(tester);
      await _search(tester, 'لا أحد');
      expect(find.text('لا نتائج لـ «لا أحد»'), findsOneWidget);
      await tester.tap(find.text('مسح البحث'));
      await settle(tester);
      expect(_rows(tester), hasLength(6));
    });

    testWidgets('no invoices yet: a worker can start a sale', (tester) async {
      await pumpInvoicesApp(tester, setup: (r) => r.empty = true);
      expect(find.text('لا فواتير بعد'), findsOneWidget);
      expect(find.text('فاتورة مبيع جديدة'), findsOneWidget);
    });

    testWidgets('an admin lists only the debts', (tester) async {
      final reader = await pumpInvoicesApp(tester, token: adminToken);
      await tester.tap(find.text('الديون'));
      await settle(tester);
      expect(find.text('مدفوعة'), findsNothing);
      reader.empty = true;
      await tester.tap(find.text('الديون'));
      await settle(tester);
      await tester.tap(find.text('الديون'));
      await settle(tester);
      expect(find.text('لا ديون'), findsOneWidget);
      reader.empty = false;
      await tester.tap(find.text('عرض كل الفواتير'));
      await settle(tester);
      expect(find.text('مدفوعة'), findsWidgets);
    });

    testWidgets('a worker has no debts filter', (tester) async {
      await pumpInvoicesApp(tester);
      expect(find.text('الديون'), findsNothing);
    });

    testWidgets('offline, then retry', (tester) async {
      final reader = await pumpInvoicesApp(
        tester,
        setup: (r) => r.failure = const ApiError(ApiErrorType.network),
      );
      expect(find.text(_offline), findsOneWidget);
      reader.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(_rows(tester), hasLength(6));
    });

    testWidgets('a row opens the invoice; back returns to the list', (
      tester,
    ) async {
      final reader = await pumpInvoicesApp(tester);
      await tester.tap(find.byType(InvoiceRowWidget).first);
      await settle(tester);
      expect(find.text('فاتورة INV-202612-00502'), findsOneWidget);
      expect(reader.invoiceReads, 1);
      appRouter(tester).pop();
      await settle(tester);
      expect(_rows(tester), hasLength(6));
      // The list refreshes when the invoice closes.
      expect(reader.queries, hasLength(2));
    });
  });

  group('invoice details', () {
    testWidgets('amounts, lines, due date and overdue', (tester) async {
      await pumpInvoicesApp(tester, location: '/invoices/500', push: true);
      expect(find.text('فاتورة INV-202612-00500'), findsOneWidget);
      expect(find.text(_laila), findsOneWidget);
      expect(find.text('غير مدفوعة'), findsOneWidget);
      expect(find.text('متأخرة'), findsOneWidget);
      expect(find.text('تاريخ الاستحقاق'), findsOneWidget);
      expect(find.text('المتبقي'), findsOneWidget);
    });

    testWidgets('a replaced invoice links to its replacement and back', (
      tester,
    ) async {
      await pumpInvoicesApp(tester, location: '/invoices/494', push: true);
      expect(find.text('مستبدلة'), findsOneWidget);
      await tester.tap(find.text('استُبدلت بالفاتورة INV-202612-00495'));
      await settle(tester);
      expect(find.text('فاتورة INV-202612-00495'), findsOneWidget);
      expect(find.text('بدل الفاتورة INV-202612-00494'), findsOneWidget);
    });

    testWidgets("a worker opening another worker's invoice", (tester) async {
      await pumpInvoicesApp(tester, location: '/invoices/497', push: true);
      expect(find.text(_foreign), findsOneWidget);
      await tester.tap(find.text('العودة إلى الفواتير'));
      await settle(tester);
      expect(_rows(tester), hasLength(6));
    });

    testWidgets('an admin opens any invoice', (tester) async {
      await pumpInvoicesApp(
        tester,
        token: adminToken,
        location: '/invoices/497',
        push: true,
      );
      expect(find.text('فاتورة INV-202612-00497'), findsOneWidget);
      expect(find.text('لين (وركر)'), findsOneWidget);
    });

    testWidgets('unknown invoice', (tester) async {
      await pumpInvoicesApp(tester, location: '/invoices/9999', push: true);
      expect(find.text('هذه الفاتورة غير موجودة'), findsOneWidget);
    });

    testWidgets('offline, then retry', (tester) async {
      final reader = await pumpInvoicesApp(
        tester,
        location: '/invoices/502',
        push: true,
      );
      reader.failure = const ApiError(ApiErrorType.network);
      appRouter(tester).go('/invoices/502');
      await settle(tester);
      expect(find.text(_offline), findsOneWidget);
      reader.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.text('فاتورة INV-202612-00502'), findsOneWidget);
    });
  });
}
