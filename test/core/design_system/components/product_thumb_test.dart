import 'dart:typed_data';

import 'package:dental_warehouse/core/design_system/components/product_thumb.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  test('initials take the first letter of up to two words', () {
    expect(ProductThumb.initialsOf('كومبوزيت فيلتك Z350'), 'كف');
    expect(ProductThumb.initialsOf('  قفازات  '), 'ق');
    expect(ProductThumb.initialsOf(''), '');
  });

  testWidgets('shows initials on every category tint', (tester) async {
    await tester.pumpComponent(
      Wrap(
        children: [
          for (var i = 0; i < 7; i++)
            ProductThumb(name: 'مادة طبعة', tintIndex: i),
        ],
      ),
    );
    expect(find.text('مط'), findsNWidgets(7));
    expect(tester.getSize(find.byType(ProductThumb).first), const Size(56, 56));
  });

  testWidgets('falls back to initials when the image fails', (tester) async {
    await tester.pumpComponent(
      ProductThumb(
        name: 'إبر تخدير',
        tintIndex: 1,
        image: MemoryImage(Uint8List.fromList([0, 1, 2])),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('إت'), findsOneWidget);
  });
}
