import 'package:dental_warehouse/core/design_system/components/quantity_stepper.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('increments and decrements within bounds', (tester) async {
    final changes = <int>[];
    await tester.pumpComponent(
      QuantityStepper(value: 2, max: 5, onChanged: changes.add),
    );
    await tester.tap(find.byTooltip('زيادة الكمية'));
    await tester.tap(find.byTooltip('إنقاص الكمية'));
    expect(changes, [3, 1]);
    expect(find.bySemanticsLabel('الكمية 2'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('buttons disable at min and max', (tester) async {
    final changes = <int>[];
    await tester.pumpComponent(
      QuantityStepper(value: 1, onChanged: changes.add),
    );
    await tester.tap(find.byTooltip('إنقاص الكمية'));
    expect(changes, isEmpty);

    await tester.pumpComponent(
      QuantityStepper(value: 5, max: 5, onChanged: changes.add),
    );
    await tester.tap(find.byTooltip('زيادة الكمية'));
    expect(changes, isEmpty);
  });

  testWidgets('disabled entirely without onChanged', (tester) async {
    await tester.pumpComponent(
      const QuantityStepper(value: 2, onChanged: null),
      dark: true,
    );
    await tester.tap(find.byTooltip('زيادة الكمية'));
    await tester.tap(find.byTooltip('إنقاص الكمية'));
    expect(find.text('2'), findsOneWidget);
    await tester.expectNoOverflowAtLargeText(
      QuantityStepper(value: 999, onChanged: (_) {}),
    );
  });
}
