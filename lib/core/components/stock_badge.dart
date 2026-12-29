import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Stock level as decided by the domain. The badge never computes it.
enum StockLevel { inStock, low, out }

/// The badge level for a product's stock status.
StockLevel stockLevelOf(StockStatus status) => switch (status) {
  StockStatus.inStock => StockLevel.inStock,
  StockStatus.low => StockLevel.low,
  StockStatus.out => StockLevel.out,
};

/// Coloured pill showing a [StockLevel] and, optionally, the quantity.
class StockBadge extends StatelessWidget {
  const new({required this.level, this.quantity, this.amount, super.key});

  final StockLevel level;
  final int? quantity;

  /// Shown instead of [quantity]: the stock in units ("4 علب و3 قطع").
  final String? amount;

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
    final shown = amount ?? quantity;
    final text = shown == null ? label : '$label · $shown';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: KRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KSpacing.s8,
          vertical: KSpacing.s4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                child: const SizedBox.square(dimension: KSpacing.s8 - 2),
              ),
            ),
            const SizedBox(width: KSpacing.s4 + 2),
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
