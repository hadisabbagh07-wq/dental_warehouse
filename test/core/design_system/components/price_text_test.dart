import 'package:dental_warehouse/core/design_system/components/price_text.dart';
import 'package:dental_warehouse/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('formats SYP and USD with tabular figures', (tester) async {
    await tester.pumpComponent(
      const Column(
        children: [
          PriceText(Money.syp(188500)),
          PriceText(Money.usdCents(4992), size: PriceSize.large),
          PriceText(Money.syp(500), size: PriceSize.small),
        ],
      ),
    );
    expect(find.text('188,500 ل.س'), findsOneWidget);
    final usd = tester.widget<Text>(find.text(r'$49.92'));
    expect(usd.textDirection, TextDirection.ltr);
    expect(
      usd.style!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(find.text('500 ل.س'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('original price is struck through and announced', (tester) async {
    await tester.pumpComponent(
      const PriceText(Money.syp(160000), original: Money.syp(188500)),
    );
    final was = tester.widget<Text>(find.text('188,500 ل.س'));
    expect(was.style!.decoration, TextDecoration.lineThrough);
    expect(find.bySemanticsLabel('السعر الأصلي 188,500 ل.س'), findsOneWidget);
    await tester.expectNoOverflowAtLargeText(
      const PriceText(Money.syp(12345678), original: Money.syp(23456789)),
    );
  });
}
