import 'dart:ui' show Tristate;

import 'package:dental_warehouse/core/design_system/components/scan_button.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('is a labelled 48dp button', (tester) async {
    var taps = 0;
    await tester.pumpComponent(ScanButton(onPressed: () => taps++));
    expect(tester.getSize(find.byType(ScanButton)).shortestSide, 48);
    expect(find.bySemanticsLabel('مسح المنتج بالكاميرا'), findsOneWidget);
    await tester.tap(find.byType(ScanButton));
    expect(taps, 1);
    await tester.expectAccessible();
  });

  testWidgets('disabled does nothing', (tester) async {
    await tester.pumpComponent(const ScanButton(onPressed: null), dark: true);
    await tester.tap(find.byType(ScanButton));
    final semantics = tester.getSemantics(
      find.bySemanticsLabel('مسح المنتج بالكاميرا'),
    );
    expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
  });
}
