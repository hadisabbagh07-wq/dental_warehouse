import 'dart:ui' show Tristate;

import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('every variant taps, and is accessible in both themes', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      for (final variant in AppButtonVariant.values) {
        var taps = 0;
        await tester.pumpComponent(
          AppButton(
            label: 'حفظ وطباعة',
            variant: variant,
            onPressed: () => taps++,
          ),
          dark: dark,
        );
        await tester.tap(find.text('حفظ وطباعة'));
        expect(taps, 1, reason: '$variant');
        await tester.expectAccessible();
      }
    }
  });

  testWidgets('disabled and loading ignore taps', (tester) async {
    var taps = 0;
    await tester.pumpComponent(
      Column(
        children: [
          const AppButton(label: 'معطل', onPressed: null),
          AppButton(label: 'يحفظ', onPressed: () => taps++, isLoading: true),
        ],
      ),
    );
    await tester.tap(find.text('معطل'));
    await tester.tap(find.text('يحفظ'));
    expect(taps, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final semantics = tester.getSemantics(find.text('يحفظ'));
    expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.expectAccessible();
  });

  testWidgets('icon and expand', (tester) async {
    await tester.pumpComponent(
      AppButton(
        label: 'إضافة منتج',
        icon: Icons.add_rounded,
        expand: true,
        onPressed: () {},
      ),
    );
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(tester.getSize(find.byType(AppButton)).width, phoneWidth - 32);
  });

  testWidgets('long labels do not overflow at text scale 1.3', (tester) async {
    await tester.expectNoOverflowAtLargeText(
      AppButton(
        label: 'حفظ الفاتورة وطباعتها وإرسالها إلى العميل الآن',
        icon: Icons.print_rounded,
        onPressed: () {},
      ),
    );
  });
}
