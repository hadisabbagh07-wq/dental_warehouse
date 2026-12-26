import 'dart:ui' as ui;

import 'package:dental_warehouse/core/components/qr_code_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../helpers/pump_component.dart';

void main() {
  const data = 'INV-202612-00013';

  testWidgets('draws the code of its data, square by square', (tester) async {
    final code = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    final side = code.moduleCount + 8;
    const scale = 4;
    final key = GlobalKey();
    await tester.pumpComponent(
      Align(
        child: RepaintBoundary(
          key: key,
          child: QrCodeView(data: data, size: (side * scale).toDouble()),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final rgba = (await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return bytes;
    }))!;
    bool darkAt(int row, int col) {
      final x = col * scale + scale ~/ 2;
      final y = row * scale + scale ~/ 2;
      return rgba.getUint8((y * side * scale + x) * 4) < 128;
    }

    for (var row = 0; row < side; row++) {
      for (var col = 0; col < side; col++) {
        final (r, c) = (row - 4, col - 4);
        final inside =
            r >= 0 && c >= 0 && r < code.moduleCount && c < code.moduleCount;
        expect(darkAt(row, col), inside && code.isDark(r, c));
      }
    }
  });

  testWidgets('a screen reader hears the number', (tester) async {
    await tester.pumpComponent(const QrCodeView(data: data, size: 104));
    expect(find.bySemanticsLabel(data), findsOneWidget);
  });
}
