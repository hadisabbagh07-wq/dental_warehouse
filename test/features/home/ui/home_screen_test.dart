import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/home/ui/widgets/seller_sales_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/new_sale_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/customers_app.dart';
import '../../../helpers/daily_sales_fakes.dart';
import '../../../helpers/pump_component.dart';

Future<ScriptedDailySalesRepo> _open(
  WidgetTester tester, {
  bool admin = false,
  ApiResult<DailySalesModel>? result,
  Completer<void>? gate,
}) async {
  final repo = ScriptedDailySalesRepo(
    result ?? Success(dailySalesExample(admin: admin)),
  )..gate = gate;
  await pumpCustomersApp(
    tester,
    token: admin ? adminToken : workerToken,
    location: '/',
    setup: (_) => sl.registerSingleton<DailySalesRepo>(repo),
  );
  return repo;
}

void main() {
  testWidgets('admin: the total as sent, then a row per seller', (
    tester,
  ) async {
    await _open(tester, admin: true);
    expect(find.text('مبيعات اليوم · 2026/12/24'), findsOneWidget);
    expect(find.text('6,910 ل.س'), findsOneWidget);
    expect(
      find.text('\u2066\$52.00\u2069 · 5 فواتير · 16 قطعة'),
      findsOneWidget,
    );
    expect(
      tester
          .widgetList<SellerSalesRowWidget>(
            find.byType(SellerSalesRowWidget, skipOffstage: false),
          )
          .map((w) => w.seller.sellerName),
      ['لين (وركر)', 'سامر (وركر)', 'ريم (الريسبشن)'],
    );
    expect(find.text('4,090 ل.س'), findsOneWidget);
    expect(find.text(r'$30.80'), findsOneWidget);
    expect(find.text('فاتورة واحدة · قطعتان'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('worker: only their own total, no rows', (tester) async {
    await _open(tester);
    expect(find.text('مبيعاتي اليوم · 2026/12/24'), findsOneWidget);
    expect(find.text('1,680 ل.س'), findsOneWidget);
    expect(find.byType(SellerSalesRowWidget), findsNothing);
    expect(find.text('حسب البائع'), findsNothing);
    await tester.expectAccessible();
  });

  testWidgets('no sales yet: says so, the actions stay', (tester) async {
    await _open(tester, result: Success(noSales(admin: false)));
    expect(find.text('لا مبيعات اليوم بعد'), findsOneWidget);
    expect(find.byType(HeroSummaryCard), findsNothing);
    expect(find.widgetWithText(AppButton, 'فاتورة مبيع جديدة'), findsOneWidget);
  });

  testWidgets('loading, then the figures', (tester) async {
    final gate = Completer<void>();
    await _open(tester, gate: gate);
    expect(
      tester.widget<HeroSummaryCard>(find.byType(HeroSummaryCard)).isLoading,
      isTrue,
    );
    gate.complete();
    await settle(tester);
    expect(find.text('1,680 ل.س'), findsOneWidget);
  });

  testWidgets('a failure shows the message; retry loads', (tester) async {
    final repo = await _open(tester, result: const Failure(serverError));
    expect(find.text('تعذّر تحميل مبيعات اليوم'), findsOneWidget);
    repo.result = Success(dailySalesExample(admin: false));
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('1,680 ل.س'), findsOneWidget);
  });

  testWidgets('a pull reloads; offline keeps the figures under a banner', (
    tester,
  ) async {
    final repo = await _open(tester);
    expect(repo.calls, 1);
    repo.result = const Failure(networkError);
    await tester.fling(
      find.text('مبيعاتي اليوم · 2026/12/24'),
      const Offset(0, 300),
      1000,
    );
    await settle(tester);
    expect(repo.calls, 2);
    expect(find.text('1,680 ل.س'), findsOneWidget);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
  });

  testWidgets('coming back from another tab or a page reloads', (tester) async {
    final repo = await _open(tester);
    appRouter(tester).go('/customers');
    await settle(tester);
    expect(repo.calls, 1);
    appRouter(tester).go('/');
    await settle(tester);
    expect(repo.calls, 2);

    await tester.tap(find.widgetWithText(AppButton, 'فاتورة مبيع جديدة'));
    await settle(tester);
    expect(find.byType(NewSaleScreen), findsOneWidget);
    expect(repo.calls, 2);
    appRouter(tester).pop();
    await settle(tester);
    expect(repo.calls, 3);
  });
}
