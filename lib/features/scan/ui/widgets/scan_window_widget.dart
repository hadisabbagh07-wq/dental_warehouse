import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

/// Darkens the camera around an aiming window, with the hint under it.
/// The default is wide, the shape of a barcode; the photo camera uses a
/// taller one for a box.
class ScanWindowWidget extends StatelessWidget {
  const new({required this.hint, this.heightFactor = .55, super.key});

  final String hint;

  /// The window's height as a share of its width.
  final double heightFactor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final width = context.widthPercent(78) > KSpacing.scanWindowMaxWidth
        ? KSpacing.scanWindowMaxWidth
        : context.widthPercent(78);
    final window = Size(width, width * heightFactor);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: CustomPaint(
            painter: _WindowPainter(
              window: window,
              scrim: colors.scrim,
              frame: colors.primary,
            ),
          ),
        ),
        Align(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              top: window.height + KSpacing.s32 * 2,
              start: KSpacing.s24,
              end: KSpacing.s24,
            ),
            child: Text(
              hint,
              textAlign: TextAlign.center,
              style: context.typo.label.copyWith(color: colors.navForeground),
            ),
          ),
        ),
      ],
    );
  }
}

class _WindowPainter extends CustomPainter {
  const new({required this.window, required this.scrim, required this.frame});

  final Size window;
  final Color scrim;
  final Color frame;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: window.width,
      height: window.height,
    );
    final hole = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(KRadii.card),
    );
    canvas
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(Offset.zero & size),
          Path()..addRRect(hole),
        ),
        Paint()..color = scrim,
      )
      ..drawRRect(
        hole,
        Paint()
          ..color = frame
          ..style = PaintingStyle.stroke
          ..strokeWidth = KSpacing.s4 - 1,
      );
  }

  @override
  bool shouldRepaint(_WindowPainter old) =>
      old.window != window || old.scrim != scrim || old.frame != frame;
}
