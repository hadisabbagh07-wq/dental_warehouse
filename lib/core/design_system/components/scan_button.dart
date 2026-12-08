import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the camera to recognise a product. Icon-only, so it carries an
/// Arabic semantics label and tooltip.
class ScanButton extends StatelessWidget {
  const new({required this.onPressed, this.size, super.key});

  final VoidCallback? onPressed;

  /// Defaults to the 48dp minimum touch target.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onPressed != null;
    final dimension = size ?? AppSpacing.minTouchTarget;
    final label = context.l10n.scanProduct;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: dimension,
          child: Material(
            color: enabled ? colors.primary : colors.surfaceAlt,
            borderRadius: AppRadii.thumbAll,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Icon(
                Icons.qr_code_scanner_rounded,
                color: enabled ? colors.onPrimary : colors.muted,
                size: AppSpacing.s24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
