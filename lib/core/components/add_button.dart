import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "+" that puts a product on the open invoice; null [onPressed] disables it.
class AddButton extends StatelessWidget {
  const new({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onPressed != null;
    return IconButton(
      onPressed: onPressed,
      tooltip: context.l10n.addToInvoice,
      constraints: const BoxConstraints.tightFor(
        width: KSpacing.minTouchTarget,
        height: KSpacing.minTouchTarget,
      ),
      style: IconButton.styleFrom(
        backgroundColor: enabled ? colors.primaryTint : colors.surfaceAlt,
        shape: const RoundedRectangleBorder(borderRadius: KRadii.thumbAll),
      ),
      icon: Icon(
        Icons.add_rounded,
        color: enabled ? colors.primaryStrong : colors.muted,
      ),
    );
  }
}
