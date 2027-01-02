import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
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
  testWidgets('dental cards show student and doctor prices from the server', (
    tester,
  ) async {
    await pumpCatalogApp(tester, token: adminToken);
    expect(find.text(_composite), findsOneWidget);
    expect(find.text('CMP-101'), findsOneWidget);
    expect(find.text('5,320 ل.س'), findsWidgets, reason: 'student');
    expect(find.text('5,990 ل.س'), findsWidgets, reason: 'doctor');
    expect(find.text('6,880 ل.س'), findsNothing, reason: 'public: pharmacy');
    expect(find.text('طالب'), findsWidgets);
    expect(find.text('طبيب'), findsWidgets);
    expect(find.text('عموم'), findsNothing);
    await tester.expectAccessible();
  });

  testWidgets('pharmacy cards show pharmacist and public prices', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await _type(tester, 'أموكسيسيلين');
    expect(find.text('MED-004'), findsOneWidget);
    expect(find.text('صيدلي'), findsOneWidget);
    expect(find.text('190 ل.س'), findsOneWidget);
    expect(find.text('عموم'), findsOneWidget);
    expect(find.text('230 ل.س'), findsOneWidget);
    expect(find.text('طالب'), findsNothing);
  });

  testWidgets('inactive products are never listed', (tester) async {
    await pumpCatalogApp(tester);
    await _type(tester, 'متوقف');
    expect(find.text('لا منتجات مطابقة'), findsOneWidget);
  });

  testWidgets('a list too short to scroll still loads the next pages', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(
      tester,
      setup: (_) => tester.view.physicalSize = const Size(400, 6000),
    );
    await settle(tester);
    expect([for (final q in repo.queries) q.page], containsAll([1, 2]));
  });

  testWidgets('products that could not be read are counted, not silent', (
    tester,
  ) async {
    await pumpCatalogApp(tester, setup: (repo) => repo.unreadable = 3);
    expect(find.text('تعذّر عرض 3 منتجات'), findsOneWidget);
  });

  testWidgets('the currency toggle switches every price and is remembered', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.tap(find.text('دولار'));
    await settle(tester);
    expect(find.text(r'$45.00'), findsWidgets);
    expect(find.text('5,990 ل.س'), findsNothing);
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

  testWidgets('search by name, product code, manufacturer or barcode', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await _type(tester, 'فوجي');
    expect(find.byType(ProductCard), findsNWidgets(2));
    await _type(tester, 'Sensodyne');
    expect(find.text('معجون أسنان للحساسية (75 مل)'), findsOneWidget);
    await _type(tester, 'END-137');
    expect(find.text('معجون حشو أقنية AH Plus'), findsOneWidget);
    await _type(tester, '6291000000532');
    expect(find.text('جهاز تصليب ضوئي LED'), findsOneWidget);
    expect(find.byType(ProductCard), findsOneWidget);
  });

  testWidgets('category chips pick a main category; "الكل" shows all', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(tester);
    await tester.tap(find.text('صيدلية'));
    await settle(tester);
    expect(find.text('باراسيتامول 500 ملغ (20 حبة)'), findsOneWidget);
    expect(find.text(_composite), findsNothing);
    expect(repo.queries.last.categoryId, 200);
    await tester.tap(find.text('الكل').first);
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
    expect(repo.queries.last.categoryId, isNull);
  });

  final rows = find.byType(CategoryChipsBarWidget);

  Finder chip(Finder row, String label) => find.descendant(
    of: row,
    matching: find.widgetWithText(SelectChip, label),
  );

  bool chosen(WidgetTester tester, Finder row, String label) =>
      tester.widget<SelectChip>(chip(row, label)).selected;

  testWidgets('a main category shows its subcategories in a second row', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(tester);
    expect(rows, findsOneWidget, reason: '"الكل" has no subcategories');

    await tester.tap(chip(rows, 'صيدلية'));
    await settle(tester);
    expect(rows, findsNWidgets(2));
    expect(chosen(tester, rows.last, 'الكل'), isTrue);

    await tester.tap(chip(rows.last, 'مضادات حيوية'));
    await settle(tester);
    expect(repo.queries.last.categoryId, 202);
    expect(chosen(tester, rows.first, 'صيدلية'), isTrue);
    expect(chosen(tester, rows.last, 'مضادات حيوية'), isTrue);
    expect(chosen(tester, rows.last, 'الكل'), isFalse);
    await tester.expectAccessible();

    await tester.drag(rows.last, const Offset(-600, 0));
    await settle(tester);
    await tester.tap(chip(rows.last, 'الكل'));
    await settle(tester);
    expect(repo.queries.last.categoryId, 200);

    await tester.tap(chip(rows.first, 'الكل'));
    await settle(tester);
    expect(rows, findsOneWidget);
    expect(repo.queries.last.categoryId, isNull);
  });

  testWidgets('another main category starts its row at "الكل"', (tester) async {
    final repo = await pumpCatalogApp(tester);
    await tester.tap(chip(rows, 'مستلزمات طب الأسنان'));
    await settle(tester);
    await tester.drag(rows.last, const Offset(600, 0));
    await settle(tester);
    await tester.tap(chip(rows.last, 'أجهزة صغيرة'));
    await settle(tester);
    expect(repo.queries.last.categoryId, 8);

    await tester.tap(chip(rows.first, 'صيدلية'));
    await settle(tester);
    expect(repo.queries.last.categoryId, 200);
    expect(chosen(tester, rows.last, 'الكل'), isTrue);
    expect(chip(rows.last, 'الكل').hitTestable(), findsOneWidget);
  });

  testWidgets('no second row for a main category without subcategories', (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      setup: (r) => r.tree = const [
        CategoryTreeModel(id: 200, name: 'مختبرات', type: .category),
      ],
    );
    await tester.tap(chip(rows, 'مختبرات'));
    await settle(tester);
    expect(chosen(tester, rows, 'مختبرات'), isTrue);
  });

  Future<void> tapInSheet(WidgetTester tester, String label) async {
    final target = find.descendant(
      of: find.byType(CatalogFilterSheetWidget),
      matching: find.text(label),
    );
    // To the top of the sheet's list, clear of its sticky footer.
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle(tester);
  }

  testWidgets('the filter sheet: subcategory, manufacturer, live count', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(tester);
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    // The footer is sticky: the count is visible before any scrolling.
    expect(find.text('عرض 67 منتجاً'), findsOneWidget);
    expect(find.text('التصنيف الفرعي'), findsNothing);
    await tapInSheet(tester, 'صيدلية');
    expect(find.text('عرض 7 منتجات'), findsOneWidget);
    await tapInSheet(tester, 'مضادات حيوية');
    expect(find.text('عرض منتجين'), findsOneWidget);
    await tapInSheet(tester, 'Hayat Pharma');
    expect(find.text('عرض منتج واحد'), findsOneWidget);
    await tester.tap(find.text('عرض منتج واحد'));
    await settle(tester);
    expect(find.text('أزيترومايسين 500 ملغ (3 حبات)'), findsOneWidget);
    expect(find.byType(ProductCard), findsOneWidget);
    expect(repo.queries.last.categoryId, 202);
    expect(repo.queries.last.manufacturer, 'Hayat Pharma');
    expect(find.text('2'), findsOneWidget, reason: 'badge');
    expect(find.bySemanticsLabel(RegExp('2 فلاتر مفعّلة')), findsOneWidget);
  });

  testWidgets('the filter sheet and the chip rows show the same choice', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.tap(chip(rows, 'صيدلية'));
    await settle(tester);
    await tester.tap(chip(rows.last, 'مضادات حيوية'));
    await settle(tester);

    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    final sheet = find.byType(CatalogFilterSheetWidget);
    expect(chosen(tester, sheet, 'صيدلية'), isTrue);
    expect(chosen(tester, sheet, 'مضادات حيوية'), isTrue);

    await tapInSheet(tester, 'عناية بالفم');
    await tester.tap(find.textContaining(RegExp('^عرض')));
    await settle(tester);
    expect(chosen(tester, rows.last, 'عناية بالفم'), isTrue);
    expect(chosen(tester, rows.last, 'مضادات حيوية'), isFalse);
    expect(
      chip(rows.last, 'عناية بالفم').hitTestable(),
      findsOneWidget,
      reason: 'the row scrolls to the choice made in the sheet',
    );
  });

  testWidgets('low stock includes products that are out', (tester) async {
    await pumpCatalogApp(tester);
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    await tapInSheet(tester, 'منخفض أو نافد');
    await tester.tap(find.textContaining(RegExp('^عرض')));
    await settle(tester);
    expect(find.text('غلاس أينومر فوجي II LC'), findsOneWidget, reason: 'out');
    expect(find.text(_composite), findsNothing, reason: 'in stock');
  });

  testWidgets('"مسح الكل" unselects every filter and keeps the sheet open', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
    final clear = find.widgetWithText(AppButton, 'مسح الكل');
    expect(tester.widget<AppButton>(clear).onPressed, isNull);
    await tapInSheet(tester, 'صيدلية');
    expect(find.text('عرض 7 منتجات'), findsOneWidget);
    await tester.tap(clear);
    await settle(tester);
    expect(find.text('عرض 67 منتجاً'), findsOneWidget);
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
    await tapInSheet(tester, 'صيدلية');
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

  testWidgets('SYP comes from the server, with no exchange rate needed', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    expect(find.text('الأسعار بالدولار: تعذّر جلب سعر الصرف.'), findsNothing);
    expect(find.text('5,990 ل.س'), findsWidgets);
  });

  testWidgets('fits at text scale 1.3', (tester) async {
    await pumpCatalogApp(tester, textScale: 1.3);
    expect(tester.takeException(), isNull);
  });
}
