import 'dart:async';

import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/products/ui/widgets/cost_price_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_details_skeleton_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/tier_price_card_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, networkError, serverError, settle;
import '../../../../helpers/pump_component.dart';

const _composite = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2';
const _retry = 'إعادة المحاولة';
const _costLabel = 'سعر التكلفة';
const _costSyp = '416,000 ل.س'; // $32.00 x 13,000
const _costUsd = r'$32.00';

Finder get _wholesaleCards => find.byWidgetPredicate(
  (w) =>
      w is CostPriceCardWidget ||
      (w is TierPriceCardWidget && w.price.tier == PriceTier.wholesale),
);

/// Every text in the tree, so a hidden or off-screen amount is still found.
Iterable<String> _allText(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(
    find.byType(Text, skipOffstage: false),
  ))
    t.data ?? t.textSpan?.toPlainText() ?? '',
  for (final t in tester.widgetList<RichText>(
    find.byType(RichText, skipOffstage: false),
  ))
    t.text.toPlainText(),
];

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
  await settle(tester);
}

void main() {
  testWidgets('Worker: retail and student at 13,000, no cost card anywhere', (
    tester,
  ) async {
    await pumpCatalogApp(tester, location: '/products/1');
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    expect(find.text(_composite), findsOneWidget);
    expect(find.text('3M · حشوات وكومبوزيت'), findsOneWidget);
    expect(find.text('لا توجد صورة بعد'), findsOneWidget);
    expect(find.text('سعر المبيع'), findsOneWidget);
    expect(find.text('585,000 ل.س'), findsOneWidget);
    expect(find.text('سعر الطالب'), findsOneWidget);
    expect(find.text('520,000 ل.س'), findsOneWidget);
    expect(find.text('بسعر صرف 13,000'), findsNWidgets(2));

    expect(find.byType(TierPriceCardWidget), findsNWidgets(2));
    expect(_wholesaleCards, findsNothing);
    final texts = _allText(tester);
    expect(texts, isNot(contains(_costLabel)));
    expect(texts.where((t) => t.contains('416,000')), isEmpty);
    await tester.expectAccessible();
  });

  testWidgets('Worker in USD: still no cost amount anywhere', (tester) async {
    await pumpCatalogApp(
      tester,
      location: '/products/1',
      currency: Currency.usd,
    );
    expect(find.text(r'$45.00'), findsOneWidget);
    expect(find.text(r'$40.00'), findsOneWidget);
    expect(find.textContaining('بسعر صرف'), findsNothing);
    expect(_wholesaleCards, findsNothing);
    expect(_allText(tester).where((t) => t.contains(_costUsd)), isEmpty);
  });

  testWidgets('Admin: the cost is hidden until the eye is pressed', (
    tester,
  ) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    expect(find.byType(CostPriceCardWidget), findsOneWidget);
    expect(find.text(_costLabel), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('سعر التكلفة مخفي')), findsOneWidget);
    // Hidden means not in the tree at all, not just covered.
    expect(_allText(tester).where((t) => t.contains('416,000')), isEmpty);
    expect(find.text('بسعر صرف 13,000'), findsNWidgets(2));

    await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
    await settle(tester);
    expect(find.text(_costSyp), findsOneWidget);
    expect(find.text('بسعر صرف 13,000'), findsNWidgets(3));
    await tester.expectAccessible();

    await tester.tap(find.text('دولار'));
    await settle(tester);
    expect(find.text(_costUsd), findsOneWidget);

    await tester.tap(find.byTooltip('إخفاء سعر التكلفة'));
    await settle(tester);
    expect(find.text(_costUsd), findsNothing);
  });

  testWidgets('the cost is muted grey, never the blue of selling prices', (
    tester,
  ) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
    await settle(tester);
    final context = tester.element(find.byType(CostPriceCardWidget));
    final colors = context.colors;
    final cost = tester.widget<Text>(find.text(_costSyp));
    final retail = tester.widget<Text>(find.text('585,000 ل.س'));
    expect(cost.style!.color, colors.ink);
    expect(retail.style!.color, colors.primaryStrong);
    expect(cost.style!.fontSize, lessThan(retail.style!.fontSize!));
  });

  testWidgets('leaving the page hides the cost again', (tester) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
    await settle(tester);
    expect(find.text(_costSyp), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text(_composite));
    await settle(tester);
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    expect(find.text(_costSyp), findsNothing);
  });

  testWidgets('another tab, or the app in the background, hides the cost', (
    tester,
  ) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
    await settle(tester);

    // Switch tab and back: the details page stayed alive, offstage.
    appRouter(tester).go('/customers');
    await settle(tester);
    appRouter(tester).go('/products/1');
    await settle(tester);
    expect(find.byTooltip('إظهار سعر التكلفة'), findsOneWidget);
    expect(find.text(_costSyp), findsNothing);

    await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text(_costSyp), findsNothing);
  });

  for (final (id, quantity, badge) in [
    (1, '40 محقنة', 'متوفر'),
    (2, '6 محقنة', 'كمية قليلة'),
    (5, '0 علبة', 'نفد من المخزون'),
  ]) {
    testWidgets('stock of product $id: quantity with unit and "$badge"', (
      tester,
    ) async {
      await pumpCatalogApp(tester, location: '/products/$id');
      await _scrollTo(tester, find.text(badge));
      expect(find.textContaining(quantity), findsWidgets);
    });
  }

  testWidgets('barcode and SKU are left-to-right and copy to the clipboard', (
    tester,
  ) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpCatalogApp(tester, location: '/products/1');
    await _scrollTo(tester, find.text('CMP-101'));
    final barcode = tester.widget<Text>(find.text('6291000000001'));
    expect(barcode.textDirection, TextDirection.ltr);

    await tester.tap(find.byTooltip('نسخ الباركود'));
    await settle(tester);
    expect(copied, ['6291000000001']);
    expect(find.text('تم النسخ'), findsOneWidget);

    await tester.tap(find.byTooltip('نسخ رمز المنتج'));
    await settle(tester);
    expect(copied.last, 'CMP-101');
  });

  testWidgets('no barcode: "بدون باركود" and nothing to copy', (tester) async {
    await pumpCatalogApp(tester, location: '/products/9');
    await _scrollTo(tester, find.text('بدون باركود'));
    expect(find.byTooltip('نسخ الباركود'), findsNothing);
    expect(find.byTooltip('نسخ رمز المنتج'), findsOneWidget);
  });

  testWidgets('opens from the catalog; back keeps the search', (tester) async {
    await pumpCatalogApp(tester);
    await tester.enterText(find.byType(TextField).last, 'فيلتك');
    await settle(tester);
    final cards = find.byType(ProductCard).evaluate().length;
    await tester.tap(find.text(_composite));
    await settle(tester);
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    expect(find.text('تفاصيل المنتج'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(ProductDetailsScreen), findsNothing);
    expect(find.text('فيلتك'), findsOneWidget);
    expect(find.byType(ProductCard), findsNWidgets(cards));
  });

  testWidgets('not found: says so and goes back to the catalog', (
    tester,
  ) async {
    await pumpCatalogApp(tester, location: '/products/9999');
    expect(find.text('هذا المنتج غير موجود'), findsOneWidget);
    await tester.tap(find.text('العودة إلى المنتجات'));
    await settle(tester);
    expect(find.byType(ProductDetailsScreen), findsNothing);
    expect(find.byType(ProductCard), findsWidgets);
  });

  testWidgets('a malformed id is not found', (tester) async {
    await pumpCatalogApp(tester, location: '/products/abc');
    expect(find.text('هذا المنتج غير موجود'), findsOneWidget);
  });

  testWidgets('skeleton while loading', (tester) async {
    final gate = Completer<void>();
    final repo = await pumpCatalogApp(tester);
    repo.gate = gate;
    appRouter(tester).go('/products/1');
    await settle(tester);
    expect(find.byType(ProductDetailsSkeletonWidget), findsOneWidget);
    gate.complete();
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
  });

  testWidgets('error and offline states retry', (tester) async {
    final repo = await pumpCatalogApp(
      tester,
      location: '/products/1',
      setup: (r) => r.failure = serverError,
    );
    expect(find.text('تعذّر تحميل المنتج'), findsOneWidget);

    repo.failure = networkError;
    await tester.tap(find.text(_retry));
    await settle(tester);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);

    repo.failure = null;
    await tester.tap(find.text(_retry));
    await settle(tester);
    expect(find.text(_composite), findsOneWidget);
  });

  testWidgets('no exchange rate: USD prices with a note', (tester) async {
    await pumpCatalogApp(tester, location: '/products/1', rateOffline: true);
    expect(find.text(r'$45.00'), findsOneWidget);
    expect(find.text('الأسعار بالدولار: تعذّر جلب سعر الصرف.'), findsOneWidget);
    expect(find.textContaining('بسعر صرف'), findsNothing);
  });

  testWidgets('no overflow at 1.3x text, Admin with the cost shown', (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      textScale: 1.3,
    );
    await _scrollTo(tester, find.byTooltip('إظهار سعر التكلفة'));
    await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text(_costSyp), findsOneWidget);
  });
}
