import 'dart:ui' show Tristate;

import 'package:dental_warehouse/core/design_system/components/bottom_pill_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

const _items = [
  PillNavItem(icon: Icons.home_rounded, label: 'الرئيسية'),
  PillNavItem(icon: Icons.inventory_2_rounded, label: 'المنتجات'),
  PillNavItem(icon: Icons.receipt_long_rounded, label: 'الفواتير'),
  PillNavItem(icon: Icons.people_alt_rounded, label: 'العملاء'),
];

void main() {
  testWidgets('selected item shows its label; others are named for a11y', (
    tester,
  ) async {
    final picks = <int>[];
    var actions = 0;
    await tester.pumpComponent(
      BottomPillNav(
        items: _items,
        currentIndex: 0,
        onSelected: picks.add,
        onAction: () => actions++,
      ),
    );
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('الفواتير'), findsNothing);
    expect(find.bySemanticsLabel('الفواتير'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.receipt_long_rounded));
    await tester.tap(find.bySemanticsLabel('إنشاء فاتورة جديدة'));
    expect(picks, [2]);
    expect(actions, 1);
    final home = tester.getSemantics(find.bySemanticsLabel('الرئيسية'));
    expect(home.flagsCollection.isSelected, Tristate.isTrue);
    await tester.expectAccessible();
  });

  testWidgets('every tab selected, both themes, no overflow at 1.3', (
    tester,
  ) async {
    for (var i = 0; i < _items.length; i++) {
      await tester.expectNoOverflowAtLargeText(
        BottomPillNav(
          items: _items,
          currentIndex: i,
          onSelected: (_) {},
          onAction: null,
          actionLabel: 'فاتورة',
        ),
      );
    }
  });
}
