import 'package:dental_warehouse/core/components/side_by_side.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_component.dart';

void main() {
  const pair = SideBySide(
    children: [
      SizedBox(key: Key('a'), height: 48),
      Text('b'),
    ],
  );

  testWidgets('shares one row at the normal text size', (tester) async {
    await tester.pumpComponent(pair);
    final a = tester.getRect(find.byKey(const Key('a')));
    final b = tester.getRect(find.text('b'));
    expect(b.right, lessThan(a.left));
  });

  testWidgets('stacks when the text is large', (tester) async {
    await tester.pumpComponent(pair, textScale: 1.3);
    final a = tester.getRect(find.byKey(const Key('a')));
    expect(tester.getRect(find.text('b')).top, greaterThan(a.bottom));
  });
}
