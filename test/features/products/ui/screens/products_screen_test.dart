import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/catalog_filter_sheet_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/category_chips_bar_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart'
    show adminToken, networkError, serverError, settle;
import '../../../../helpers/pump_component.dart';

const _composite = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2';
const _retry = 'إعادة المحاولة';

Finder get _search => find.descendant(
  of: find.byType(Scaffold).last,
  matching: find.byType(TextField),
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_search, text);
  await settle(tester);
}

void main() {
  testWidgets('retail and student prices in SYP at 13,000, no wholesale', (
    tester,
  ) async {
    // An admin may see wholesale, but never on the catalog cards.
    await pumpCatalogApp(tester, token: adminToken);
    expect(find.text(_composite), findsOneWidget);
    expect(find.text('CMP-101'), findsOneWidget);
    expect(find.text('585,000 ل.س'), findsWidgets, reason: r'$45.00 retail');
    expect(find.text('520,000 ل.س'), findsWidgets, reason: r'$40.00 student');
    expect(find.text('416,000 ل.س'), findsNothing, reason: r'$32.00 cost');
    expect(find.text('مفرق'), findsWidgets);
    expect(find.text('طلاب'), findsWidgets);
    await tester.expectAccessible();
  });

  testWidgets('the currency toggle switches every price and is remembered', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.tap(find.text('دولار'));
    await settle(tester);
    expect(find.text(r'$45.00'), findsWidgets);
    expect(find.text('585,000 ل.س'), findsNothing);
    final element = tester.element(find.byType(ProductCard).first);
    expect(element.read<CurrencyCubit>().state, Currency.usd);
  });

  testWidgets('a saved USD choice is used from the start', (tester) async {
    await pumpCatalogApp(tester, currency: Currency.usd);
    expect(find.text(r'$45.00'), findsWidgets);
  });

  testWidgets('scan is live and opens the scanner', (tester) async {
    await pumpCatalogApp(tester);
    final scan = tester.widget<ScanButton>(find.byType(ScanButton));
    expect(scan.onPressed, isNotNull);
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
    expect(find.text('مسح الباركود'), findsOneWidget);
  });

  testWidgets('search by name, SKU or barcode', (tester) async {
    await pumpCatalogApp(tester);
    await _type(tester, 'فوجي');
    expect(find.byType(ProductCard), findsNWidgets(2));
    await _type(tester, 'END-137');
    expect(find.text('معجون حشو أقنية AH Plus'), findsOneWidget);
    await _type(tester, '6291000000532');
    expect(find.text('جهاز تصليب ضوئي LED'), findsOneWidget);
    expect(find.byType(ProductCard), findsOneWidget);
  });

  testWidgets('category chips pick one category; "الكل" shows all', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.scrollUntilVisible(
      find.text('تقويم'),
      100,
      scrollable: find.descendant(
        of: find.byType(CategoryChipsBarWidget),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('تقويم'));
    await settle(tester);
    expect(find.text('براكيتات معدنية روث 0.022'), findsOneWidget);
    expect(find.text(_composite), findsNothing);
    await tester.scrollUntilVisible(
      find.text('الكل'),
      -100,
      scrollable: find.descendant(
        of: find.byType(CategoryChipsBarWidget),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('الكل'));
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
  });

  Future<void> tapInSheet(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(
      find.text(label),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -150));
    await tester.pump();
    await tester.tap(find.text(label));
    await settle(tester);
  }

  testWidgets('the filter sheet counts live and applies the filters', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    // The footer is sticky: the count is visible before any scrolling.
    expect(find.text('عرض 60 منتجاً'), findsOneWidget);
    await tapInSheet(tester, 'نفد');
    expect(find.text('عرض 5 منتجات'), findsOneWidget);
    await tester.tap(find.text('عرض 5 منتجات'));
    await settle(tester);
    expect(find.text('غلاس أينومر فوجي II LC'), findsOneWidget);
    expect(find.text(_composite), findsNothing, reason: 'in stock');
    expect(find.text('1'), findsOneWidget, reason: 'badge');
    expect(find.bySemanticsLabel(RegExp('1 فلاتر مفعّلة')), findsOneWidget);
  });

  testWidgets('"مسح الكل" unselects every filter and keeps the sheet open', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    final clear = find.widgetWithText(AppButton, 'مسح الكل');
    expect(tester.widget<AppButton>(clear).onPressed, isNull);
    await tapInSheet(tester, 'منخفض');
    expect(find.text('عرض 8 منتجات'), findsOneWidget);
    await tester.tap(clear);
    await settle(tester);
    expect(find.text('عرض 60 منتجاً'), findsOneWidget);
    expect(find.byType(CatalogFilterSheetWidget), findsOneWidget);
  });

  testWidgets('the count includes the search text; zero cannot be applied', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await _type(tester, 'فيلتك');
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    expect(find.text('عرض منتجين'), findsOneWidget);
    await tapInSheet(tester, 'نفد');
    expect(find.text('لا توجد نتائج'), findsOneWidget);
    final apply = find.widgetWithText(AppButton, 'لا توجد نتائج');
    expect(tester.widget<AppButton>(apply).onPressed, isNull);
  });

  testWidgets('no results offers to clear search and filters', (tester) async {
    await pumpCatalogApp(tester);
    await _type(tester, 'لا يوجد منتج بهذا الاسم');
    expect(find.text('لا منتجات مطابقة'), findsOneWidget);
    await tester.tap(find.text('مسح الفلاتر'));
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
    expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
  });

  testWidgets('loading shows skeleton cards', (tester) async {
    final gate = Completer<void>();
    await pumpCatalogApp(tester, setup: (r) => r.gate = gate);
    expect(find.byType(ProductCardSkeleton), findsWidgets);
    gate.complete();
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
  });

  testWidgets('an empty catalog says so', (tester) async {
    await pumpCatalogApp(tester, seed: const []);
    expect(find.text('لا توجد منتجات بعد'), findsOneWidget);
  });

  testWidgets('error and offline states retry', (tester) async {
    final repo = await pumpCatalogApp(
      tester,
      setup: (r) => r.failure = serverError,
    );
    expect(find.text('تعذّر تحميل المنتجات'), findsOneWidget);
    repo.failure = networkError;
    await tester.tap(find.text(_retry));
    await settle(tester);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    repo.failure = null;
    await tester.tap(find.text(_retry));
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
  });

  testWidgets('offline from the device cache: a banner with the time', (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      setup: (r) => r.cachedAt = DateTime(2026, 12, 9, 7, 30),
    );
    expect(find.byType(StatusBanner), findsOneWidget);
    expect(find.textContaining('آخر بيانات محفوظة'), findsOneWidget);
    expect(find.text(_composite), findsOneWidget);
  });

  testWidgets('without an exchange rate prices stay in USD with a note', (
    tester,
  ) async {
    await pumpCatalogApp(tester, rateOffline: true);
    expect(find.text('الأسعار بالدولار: تعذّر جلب سعر الصرف.'), findsOneWidget);
    expect(find.text(r'$45.00'), findsWidgets);
    expect(find.textContaining('ل.س'), findsNothing);
  });

  testWidgets('fits at text scale 1.3', (tester) async {
    await pumpCatalogApp(tester, textScale: 1.3);
    expect(tester.takeException(), isNull);
  });
}
