import 'dart:typed_data';

import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_component.dart';

void main() {
  test('initials take the first letter of up to two words', () {
    expect(ProductThumb.initialsOf('كومبوزيت فيلتك Z350'), 'كف');
    expect(ProductThumb.initialsOf('  قفازات  '), 'ق');
    expect(ProductThumb.initialsOf(''), '');
  });

  test('initials skip words that start with a digit or a symbol', () {
    expect(ProductThumb.initialsOf('باراسيتامول 500 ملغ (20 حبة)'), 'بم');
    expect(ProductThumb.initialsOf('أموكسيسيلين 500 ملغ'), 'أم');
    expect(ProductThumb.initialsOf('3M ESPE'), 'E');
    expect(ProductThumb.initialsOf('500'), '');
  });

  test('image_url: a picture when present, none when missing or blank', () {
    expect(
      ProductThumb.imageFor(' https://x.test/p.jpg '),
      const NetworkImage('https://x.test/p.jpg'),
    );
    expect(ProductThumb.imageFor(null), isNull);
    expect(ProductThumb.imageFor('  '), isNull);
  });

  testWidgets('a loaded image replaces the initials', (tester) async {
    // A 1×1 PNG.
    final png = MemoryImage(
      Uint8List.fromList(const [
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, //
        0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73,
        68, 65, 84, 120, 156, 99, 248, 207, 192, 240, 31, 0, 5, 0, 1, 255,
        137, 153, 61, 29, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
      ]),
    );
    await tester.pumpComponent(
      ProductThumb(name: 'إبر تخدير', tintIndex: 1, image: png),
    );
    await tester.runAsync(
      () => precacheImage(png, tester.element(find.byType(ProductThumb))),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('إت'), findsNothing);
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
