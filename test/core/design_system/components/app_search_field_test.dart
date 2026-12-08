import 'package:dental_warehouse/core/design_system/components/app_search_field.dart';
import 'package:dental_warehouse/core/design_system/components/scan_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('shows the Arabic hint and reports typing', (tester) async {
    final typed = <String>[];
    await tester.pumpComponent(AppSearchField(onChanged: typed.add));
    expect(find.text('ابحث باسم المنتج أو الرمز'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'كومبوزيت');
    expect(typed, ['كومبوزيت']);
  });

  testWidgets('clear button appears with text and clears it', (tester) async {
    final typed = <String>[];
    await tester.pumpComponent(AppSearchField(onChanged: typed.add));
    expect(find.byTooltip('مسح نص البحث'), findsNothing);
    await tester.enterText(find.byType(TextField), 'إبر');
    await tester.pump();
    await tester.tap(find.byTooltip('مسح نص البحث'));
    await tester.pump();
    expect(find.text('إبر'), findsNothing);
    expect(typed.last, '');
    await tester.expectAccessible();
  });

  testWidgets('scan action only when provided, disabled with the field', (
    tester,
  ) async {
    var scans = 0;
    await tester.pumpComponent(const AppSearchField());
    expect(find.byType(ScanButton), findsNothing);

    await tester.pumpComponent(AppSearchField(onScan: () => scans++));
    await tester.tap(find.byType(ScanButton));
    expect(scans, 1);
    await tester.expectAccessible();

    await tester.pumpComponent(
      AppSearchField(onScan: () => scans++, enabled: false),
    );
    await tester.tap(find.byType(ScanButton));
    expect(scans, 1);
  });

  testWidgets('uses an external controller and swaps it safely', (
    tester,
  ) async {
    final a = TextEditingController(text: 'أ');
    final b = TextEditingController(text: 'ب');
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await tester.pumpComponent(AppSearchField(controller: a));
    expect(find.text('أ'), findsOneWidget);
    await tester.pumpComponent(AppSearchField(controller: b));
    expect(find.text('ب'), findsOneWidget);
    b.text = 'ج';
    await tester.pump();
    expect(find.byTooltip('مسح نص البحث'), findsOneWidget);
  });

  testWidgets('no overflow at text scale 1.3', (tester) async {
    await tester.expectNoOverflowAtLargeText(AppSearchField(onScan: () {}));
  });
}
