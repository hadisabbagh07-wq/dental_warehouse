import 'package:dental_warehouse/core/constants/design/k_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The Sahli mark, drawn from the paths of `sahli-mark-blue.svg`. Drawn
/// rather than loaded: it is sharp at any size and in any one color, and
/// there at once when a receipt is drawn off screen for the printer.
///
/// Blue on light and white on dark, unless [color] says otherwise. It is
/// never mirrored in RTL. The name beside it says who it is, so screen
/// readers skip it.
class SahliMark extends StatelessWidget {
  const new({required this.height, this.color, super.key});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(height * _MarkPainter.bounds.size.aspectRatio, height),
        painter: _MarkPainter(
          color ?? (dark ? KColors.surface : KColors.brand),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  /// The drawn part of the SVG, in its own units.
  static const bounds = Rect.fromLTRB(84, 55, 771, 460);

  /// The S, in two strokes, and the arc over it.
  static final List<(Path, double)> _strokes = [
    (
      Path()
        ..moveTo(318, 165)
        ..cubicTo(290, 112, 248, 98, 206, 99)
        ..cubicTo(140, 101, 101, 148, 101, 203)
        ..cubicTo(101, 262, 145, 302, 203, 302)
        ..lineTo(246, 302),
      32,
    ),
    (
      Path()
        ..moveTo(170, 236)
        ..lineTo(214, 236)
        ..cubicTo(276, 236, 320, 284, 320, 344)
        ..cubicTo(320, 404, 272, 442, 212, 442)
        ..cubicTo(166, 442, 126, 420, 104, 386),
      34,
    ),
    (
      Path()
        ..moveTo(331, 98)
        ..arcToPoint(
          const Offset(542, 109),
          radius: const Radius.circular(250),
        ),
      48,
    ),
  ];

  /// The dash, the corner and the two halves of the tooth.
  static final Path _fills = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(360, 254, 70, 42),
        const Radius.circular(4),
      ),
    )
    ..addPolygon(const [
      Offset(316, 450),
      Offset(352, 450),
      Offset(352, 414),
    ], true)
    ..moveTo(495, 215)
    ..cubicTo(495, 190, 520, 185, 560, 190)
    ..cubicTo(620, 198, 650, 180, 700, 178)
    ..cubicTo(745, 176, 768, 190, 768, 215)
    ..cubicTo(735, 222, 690, 235, 655, 258)
    ..cubicTo(610, 290, 585, 360, 565, 442)
    ..lineTo(548, 442)
    ..cubicTo(520, 370, 492, 300, 495, 215)
    ..close()
    ..moveTo(652, 285)
    ..cubicTo(690, 262, 735, 250, 770, 245)
    ..cubicTo(770, 320, 720, 400, 668, 442)
    ..lineTo(662, 442)
    ..cubicTo(652, 390, 645, 330, 652, 285)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / bounds.width, size.height / bounds.height)
      ..translate(-bounds.left, -bounds.top);
    for (final (path, width) in _strokes) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }
    canvas
      ..drawPath(_fills, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
