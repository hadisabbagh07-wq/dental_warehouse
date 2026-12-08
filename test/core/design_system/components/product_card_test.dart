import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/design_system/components/product_card.dart';
import 'package:dental_warehouse/core/design_system/components/stock_badge.dart';
import 'package:dental_warehouse/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

ProductCard card({
  String name = 'كومبوزيت فيلتك Z350 XT لون A2',
  StockLevel level = StockLevel.inStock,
  VoidCallback? onTap,
  VoidCallback? onAdd,
  Money? original,
}) => ProductCard(
  name: name,
  code: 'CMP-014',
  price: const Money.syp(650000),
  originalPrice: original,
  secondaryPrice: const Money.usdCents(5000),
  stockLevel: level,
  stockQuantity: 24,
  tintIndex: 0,
  onTap: onTap,
  onAdd: onAdd,
);

void main() {
  testWidgets('shows name, code, both prices and stock', (tester) async {
    await tester.pumpComponent(card());
    expect(find.text('كومبوزيت فيلتك Z350 XT لون A2'), findsOneWidget);
    expect(find.text('CMP-014'), findsOneWidget);
    expect(find.text('650,000 ل.س'), findsOneWidget);
    expect(find.text(r'$50.00'), findsOneWidget);
    expect(find.text('متوفر · 24'), findsOneWidget);
    expect(find.byTooltip('إضافة إلى الفاتورة'), findsNothing);
  });

  testWidgets('tap and add callbacks', (tester) async {
    var taps = 0;
    var adds = 0;
    await tester.pumpComponent(card(onTap: () => taps++, onAdd: () => adds++));
    await tester.tap(find.byTooltip('إضافة إلى الفاتورة'));
    await tester.tap(find.text('CMP-014'));
    expect((taps, adds), (1, 1));
    await tester.expectAccessible();
  });

  testWidgets('out of stock disables add', (tester) async {
    var adds = 0;
    await tester.pumpComponent(
      card(level: StockLevel.out, onAdd: () => adds++),
      dark: true,
    );
    await tester.tap(find.byTooltip('إضافة إلى الفاتورة'));
    expect(adds, 0);
    expect(find.text('نفد من المخزون · 24'), findsOneWidget);
  });

  testWidgets('overridden price shows the original struck through', (
    tester,
  ) async {
    await tester.pumpComponent(card(original: const Money.syp(700000)));
    final was = tester.widget<Text>(find.text('700,000 ل.س'));
    expect(was.style!.decoration, TextDecoration.lineThrough);
  });

  testWidgets('long names wrap to two lines, no overflow at 1.3', (
    tester,
  ) async {
    final long = card(
      name:
          'قفازات فحص نتريل بدون بودرة مقاس متوسط علبة مئة قطعة لون أزرق '
          'للاستخدام الطبي اليومي',
      onAdd: () {},
      original: const Money.syp(700000),
    );
    await tester.pumpComponent(long);
    final name = tester.widget<Text>(find.textContaining('قفازات'));
    expect(name.maxLines, 2);
    expect(name.overflow, TextOverflow.ellipsis);
    await tester.expectNoOverflowAtLargeText(long);
  });

  testWidgets('skeleton has the same role', (tester) async {
    await tester.pumpComponent(ProductCard.skeleton);
    expect(find.byType(ProductCardSkeleton), findsOneWidget);
  });
}
