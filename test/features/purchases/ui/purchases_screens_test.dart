import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/purchase_details_screen.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/purchases_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/customers_app.dart'
    show adminToken, pumpCustomersApp, settle;
import '../../../helpers/pump_component.dart';

FakePurchasesRepo get _server => sl<PurchasesRepo>() as FakePurchasesRepo;

Future<void> _open(WidgetTester tester, {String location = '/purchases'}) =>
    pumpCustomersApp(tester, token: adminToken, location: location);

void main() {
  testWidgets('home "فواتير الشراء" opens the list, newest first, with no '
      'amounts', (tester) async {
    await _open(tester, location: '/');
    await tester.tap(find.widgetWithText(AppButton, 'فواتير الشراء'));
    await settle(tester);
    expect(find.byType(PurchasesScreen), findsOneWidget);
    expect(find.text('مستودع الشام'), findsOneWidget);
    expect(find.text('شركة النور للمستلزمات'), findsOneWidget);
    expect(find.text('ملغاة'), findsOneWidget);
    expect(find.text('الأصناف 2 · الكمية 110'), findsOneWidget);
    expect(find.textContaining(r'$'), findsNothing);
    expect(find.textContaining('ل.س'), findsNothing);
    await tester.expectAccessible();
  });

  testWidgets('a search narrows the list; nothing found offers to clear', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'A-7781');
    await settle(tester);
    expect(find.text('شركة الأمل للتجهيزات الطبية'), findsOneWidget);
    expect(find.text('مستودع الشام'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(find.text('لا توجد نتائج'), findsOneWidget);
    await tester.tap(find.text('مسح البحث'));
    await settle(tester);
    expect(find.text('مستودع الشام'), findsOneWidget);
  });

  testWidgets('a row opens the details: lines with quantity and stock now, '
      'no cost', (tester) async {
    await _open(tester);
    await tester.tap(find.text('شركة الأمل للتجهيزات الطبية'));
    await settle(tester);
    expect(find.byType(PurchaseDetailsScreen), findsOneWidget);
    expect(find.text('A-7781'), findsOneWidget);
    expect(find.text('الكمية 100'), findsOneWidget);
    expect(find.text('المخزون الآن 140'), findsOneWidget);
    expect(find.text('التكاليف لا تظهر في التطبيق.'), findsOneWidget);
    expect(find.textContaining(r'$'), findsNothing);
  });

  testWidgets('a missing purchase says so and goes back', (tester) async {
    await _open(tester, location: '/purchases/999');
    expect(find.text('فاتورة الشراء غير موجودة'), findsOneWidget);
  });

  testWidgets('offline: the list offers retry', (tester) async {
    await _open(tester, location: '/');
    _server.offline = true;
    await tester.tap(find.widgetWithText(AppButton, 'فواتير الشراء'));
    await settle(tester);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    _server.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('مستودع الشام'), findsOneWidget);
  });

  testWidgets('404: an old server says purchases are not available yet', (
    tester,
  ) async {
    await _open(tester, location: '/');
    _server.missing = true;
    await tester.tap(find.widgetWithText(AppButton, 'فواتير الشراء'));
    await settle(tester);
    expect(
      find.text('فواتير الشراء غير متاحة على الخادم حالياً'),
      findsOneWidget,
    );
    expect(find.text('تعذّر تحميل فواتير الشراء'), findsNothing);
    _server.missing = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('مستودع الشام'), findsOneWidget);
  });

  testWidgets('a worker has no purchases: home hides it, links go home', (
    tester,
  ) async {
    await pumpCustomersApp(tester, location: '/purchases/1');
    expect(find.byType(PurchaseDetailsScreen), findsNothing);
    expect(find.byType(PurchasesScreen), findsNothing);
    expect(find.widgetWithText(AppButton, 'فواتير الشراء'), findsNothing);
  });
}
