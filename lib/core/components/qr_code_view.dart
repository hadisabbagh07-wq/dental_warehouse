import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// A QR code of [data], black on white with its quiet zone. Its edges are
/// not smoothed, so it prints in pure black and white.
class QrCodeView extends StatelessWidget {
  const new({required this.data, required this.size, super.key});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: data,
    image: true,
    child: CustomPaint(size: Size.square(size), painter: _QrPainter(data)),
  );
}

class _QrPainter extends CustomPainter {
  const new(this.data);

  final String data;

  /// White squares kept around the code, as the standard asks.
  static const _quiet = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final code = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    final square = size.shortestSide / (code.moduleCount + _quiet * 2);
    final dark = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (var row = 0; row < code.moduleCount; row++) {
      for (var col = 0; col < code.moduleCount; col++) {
        if (!code.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTRB(
            (col + _quiet) * square,
            (row + _quiet) * square,
            min((col + _quiet + 1) * square, size.width),
            min((row + _quiet + 1) * square, size.height),
          ),
          dark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.data != data;
}
