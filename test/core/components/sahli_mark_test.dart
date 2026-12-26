import 'package:dental_warehouse/core/components/sahli_mark.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_component.dart';

const _bounds = Rect.fromLTRB(84, 55, 771, 460);

void main() {
  Future<void> pump(WidgetTester tester, {bool dark = false, Color? color}) =>
      tester.pumpComponent(
        Align(child: SahliMark(height: 64, color: color)),
        dark: dark,
      );

  final mark = find.descendant(
    of: find.byType(SahliMark),
    matching: find.byType(CustomPaint),
  );

  testWidgets('is as high as asked and keeps the shape of the logo', (
    tester,
  ) async {
    await pump(tester);
    final size = tester.getSize(mark);
    expect(size.height, 64);
    expect(size.width, closeTo(64 * _bounds.width / _bounds.height, 0.01));
  });

  for (final (dark, color, expected) in [
    (false, null, const Color(0xFF1D4ED8)),
    (true, null, const Color(0xFFFFFFFF)),
    (true, const Color(0xFF000000), const Color(0xFF000000)),
  ]) {
    testWidgets('dark: $dark, color: $color', (tester) async {
      await pump(tester, dark: dark, color: color);
      expect(mark, paints..path(color: expected));
    });
  }

  testWidgets('is not read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(find.semantics.byLabel(RegExp('.')), findsNothing);
    semantics.dispose();
  });
}
