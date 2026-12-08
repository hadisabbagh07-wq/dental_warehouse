import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Stock level as decided by the domain. The badge never computes it.
enum StockLevel { inStock, low, out }

/// Coloured pill showing a [StockLevel] and, optionally, the quantity.
class StockBadge extends StatelessWidget {
  const new({required this.level, this.quantity, super.key});

  final StockLevel level;
  final int? quantity;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final (background, foreground, dot, label) = switch (level) {
      StockLevel.inStock => (
        colors.successTint,
        colors.onSuccessTint,
        colors.success,
        l10n.stockIn,
      ),
      StockLevel.low => (
        colors.warningTint,
        colors.onWarningTint,
        colors.warning,
        l10n.stockLow,
      ),
      StockLevel.out => (
        colors.dangerTint,
        colors.onDangerTint,
        colors.danger,
        l10n.stockOut,
      ),
    };
    final text = quantity == null ? label : '$label · $quantity';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                child: const SizedBox.square(dimension: AppSpacing.s8 - 2),
              ),
            ),
            const SizedBox(width: AppSpacing.s4 + 2),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typo.caption.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
