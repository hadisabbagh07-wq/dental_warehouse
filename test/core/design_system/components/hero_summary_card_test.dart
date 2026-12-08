import 'package:dental_warehouse/core/design_system/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  const card = HeroSummaryCard(
    title: 'مبيعات اليوم',
    amount: Money.syp(12450000),
    subtitle: '18 فاتورة',
    icon: Icons.receipt_long_rounded,
  );

  testWidgets('shows title, amount and subtitle', (tester) async {
    await tester.pumpComponent(card);
    expect(find.text('مبيعات اليوم'), findsOneWidget);
    expect(find.text('12,450,000 ل.س'), findsOneWidget);
    expect(find.text('18 فاتورة'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('loading shows placeholders instead of the amount', (
    tester,
  ) async {
    await tester.pumpComponent(
      const HeroSummaryCard(
        title: 'مبيعات اليوم',
        amount: Money.syp(1),
        isLoading: true,
      ),
      dark: true,
    );
    expect(find.text('1 ل.س'), findsNothing);
    expect(find.byType(SkeletonBox), findsNWidgets(2));
  });

  testWidgets('no overflow at text scale 1.3', (tester) async {
    await tester.expectNoOverflowAtLargeText(card);
  });
}
