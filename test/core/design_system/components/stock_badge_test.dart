import 'package:dental_warehouse/core/design_system/components/stock_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('shows an Arabic label per level, with optional quantity', (
    tester,
  ) async {
    await tester.pumpComponent(
      const Column(
        children: [
          StockBadge(level: StockLevel.inStock),
          StockBadge(level: StockLevel.low, quantity: 3),
          StockBadge(level: StockLevel.out),
        ],
      ),
    );
    expect(find.text('متوفر'), findsOneWidget);
    expect(find.text('كمية قليلة · 3'), findsOneWidget);
    expect(find.text('نفد من المخزون'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('accessible and no overflow in dark and at 1.3', (tester) async {
    const badges = Wrap(
      children: [
        StockBadge(level: StockLevel.inStock, quantity: 1240),
        StockBadge(level: StockLevel.low, quantity: 3),
        StockBadge(level: StockLevel.out),
      ],
    );
    await tester.pumpComponent(badges, dark: true);
    await tester.expectAccessible();
    await tester.expectNoOverflowAtLargeText(badges);
  });
}
