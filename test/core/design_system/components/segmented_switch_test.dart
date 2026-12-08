import 'dart:ui' show Tristate;

import 'package:dental_warehouse/core/design_system/components/currency_toggle.dart';
import 'package:dental_warehouse/core/design_system/components/segmented_switch.dart';
import 'package:dental_warehouse/core/money/currency.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_component.dart';

const List<SegmentOption<int>> _options = [
  SegmentOption(value: 0, label: 'نقدي'),
  SegmentOption(value: 1, label: 'جزئي'),
  SegmentOption(value: 2, label: 'آجل'),
];

void main() {
  testWidgets('selects a segment and marks it selected', (tester) async {
    final picks = <int>[];
    await tester.pumpComponent(
      SegmentedSwitch<int>(
        options: _options,
        selected: 1,
        onChanged: picks.add,
      ),
    );
    await tester.tap(find.text('آجل'));
    expect(picks, [2]);
    final selected = tester.getSemantics(find.bySemanticsLabel('جزئي'));
    expect(selected.flagsCollection.isSelected, Tristate.isTrue);
    await tester.expectAccessible();
  });

  testWidgets('disabled ignores taps', (tester) async {
    await tester.pumpComponent(
      const SegmentedSwitch<int>(
        options: _options,
        selected: 0,
        onChanged: null,
      ),
      dark: true,
    );
    await tester.tap(find.text('آجل'));
    final semantics = tester.getSemantics(find.bySemanticsLabel('آجل'));
    expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
  });

  testWidgets('two-option CurrencyToggle', (tester) async {
    final picks = <Currency>[];
    await tester.pumpComponent(
      CurrencyToggle(selected: Currency.syp, onChanged: picks.add),
    );
    expect(find.text('ليرة'), findsOneWidget);
    await tester.tap(find.text('دولار'));
    expect(picks, [Currency.usd]);
    await tester.expectAccessible();
    await tester.expectNoOverflowAtLargeText(
      CurrencyToggle(selected: Currency.usd, onChanged: (_) {}),
    );
    await tester.expectNoOverflowAtLargeText(
      SegmentedSwitch<int>(options: _options, selected: 0, onChanged: (_) {}),
    );
  });
}
