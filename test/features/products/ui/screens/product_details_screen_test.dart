import 'dart:async';

import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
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
  testWidgets('dental: student and doctor prices, no cost for anyone', (
    tester,
  ) async {
    // An admin gets prices.cost from Laravel; the app never reads it.
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    expect(find.text(_composite), findsOneWidget);
    expect(
      find.text('3M · مستلزمات طب الأسنان › حشوات وكومبوزيت'),
      findsOneWidget,
    );
    expect(find.text('لا توجد صورة'), findsOneWidget);
    expect(find.text('سعر الطالب'), findsOneWidget);
    expect(find.text('520,000 ل.س'), findsOneWidget);
    expect(find.text('سعر الطبيب'), findsOneWidget);
    expect(find.text('585,000 ل.س'), findsOneWidget);
    expect(find.byType(TierPriceCardWidget), findsNWidgets(2));
    final texts = _allText(tester);
    expect(texts, isNot(contains('سعر التكلفة')));
    expect(texts, isNot(contains('سعر العموم')));
    expect(texts.where((t) => t.contains('بسعر صرف')), isEmpty);
    await tester.expectAccessible();
  });

  testWidgets('pharmacy: pharmacist and public prices, with a description', (
    tester,
  ) async {
    await pumpCatalogApp(tester, location: '/products/63');
    expect(find.text('سعر الصيدلي'), findsOneWidget);
    expect(find.text('18,200 ل.س'), findsOneWidget);
    expect(find.text('سعر العموم'), findsOneWidget);
    expect(find.text('22,750 ل.س'), findsOneWidget);
    expect(find.text('سعر الطالب'), findsNothing);
    await _scrollTo(tester, find.text('مضاد حيوي واسع الطيف'));
    expect(find.text('الوصف'), findsOneWidget);
  });

  testWidgets('USD shows the server amounts with 2 decimals', (tester) async {
    await pumpCatalogApp(
      tester,
      location: '/products/1',
      currency: Currency.usd,
    );
    expect(find.text(r'$40.00'), findsOneWidget);
    expect(find.text(r'$45.00'), findsOneWidget);
  });

  for (final (id, quantity, badge) in [
    (1, '40', 'متوفر'),
    (2, '6', 'كمية قليلة'),
    (5, '0', 'نفد من المخزون'),
  ]) {
    testWidgets('stock of product $id: quantity, alert and "$badge"', (
      tester,
    ) async {
      await pumpCatalogApp(tester, location: '/products/$id');
      await _scrollTo(tester, find.text(badge));
      expect(find.text(quantity), findsOneWidget);
      expect(find.textContaining('حد التنبيه: '), findsOneWidget);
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
    final barcode = tester.widget<Text>(find.text('6291000000013'));
    expect(barcode.textDirection, TextDirection.ltr);

    await tester.tap(find.byTooltip('نسخ الباركود'));
    await settle(tester);
    expect(copied, ['6291000000013']);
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

  testWidgets('an inactive product is not found', (tester) async {
    await pumpCatalogApp(tester, location: '/products/68');
    expect(find.text('هذا المنتج غير موجود'), findsOneWidget);
  });

  testWidgets('no overflow at 1.3x text', (tester) async {
    await pumpCatalogApp(tester, location: '/products/63', textScale: 1.3);
    await _scrollTo(tester, find.text('MED-004'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('image_url: the row and the details load it; a failed load '
      'falls back to the initials', (tester) async {
    const url = 'https://img.example.test/cmp-101.jpg';
    final p = fakeCatalog.first;
    final withImage = ProductModel(
      id: p.id,
      name: p.name,
      productCode: p.productCode,
      category: p.category,
      prices: p.prices,
      stockQuantity: p.stockQuantity,
      manufacturer: p.manufacturer,
      barcode: p.barcode,
      imageUrl: url,
      minStockAlert: p.minStockAlert,
    );
    await pumpCatalogApp(tester, seed: [withImage, ...fakeCatalog.skip(1)]);
    ImageProvider? imageOf(Finder thumb) =>
        tester.widget<ProductThumb>(thumb).image;
    final rowThumbs = find.descendant(
      of: find.byType(ProductCard),
      matching: find.byType(ProductThumb),
    );
    expect(imageOf(rowThumbs.first), const NetworkImage(url));
    expect(
      imageOf(rowThumbs.at(1)),
      isNull,
      reason: 'no image_url: the tint and initials',
    );

    await tester.tap(find.text(p.name).first);
    await settle(tester);
    final header = find.descendant(
      of: find.byType(ProductDetailsScreen),
      matching: find.byType(ProductThumb),
    );
    expect(imageOf(header), const NetworkImage(url));
    // Tests have no network: the load fails and the initials show.
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: header,
        matching: find.text(ProductThumb.initialsOf(p.name)),
      ),
      findsOneWidget,
    );
  });
}
