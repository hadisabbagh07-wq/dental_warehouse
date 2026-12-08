import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/design_system/components/price_text.dart';
import 'package:dental_warehouse/core/design_system/components/product_thumb.dart';
import 'package:dental_warehouse/core/design_system/components/stock_badge.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/money/money.dart';
import 'package:material_ui/material_ui.dart';

/// A product row in lists and search results.
///
/// Everything it shows is decided by the caller (price tier, stock level);
/// the card only lays it out. [onAdd] shows a "+" button, disabled when the
/// product is out of stock.
class ProductCard extends StatelessWidget {
  const new({
    required this.name,
    required this.price,
    required this.stockLevel,
    required this.tintIndex,
    this.code,
    this.originalPrice,
    this.secondaryPrice,
    this.stockQuantity,
    this.image,
    this.onTap,
    this.onAdd,
    super.key,
  });

  final String name;

  /// Shown under the name, for example "CMP-014".
  final String? code;
  final Money price;

  /// Set when the price was overridden; shown struck through.
  final Money? originalPrice;

  /// The same price in the other currency, shown small.
  final Money? secondaryPrice;
  final StockLevel stockLevel;
  final int? stockQuantity;
  final int tintIndex;
  final ImageProvider? image;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;

  /// Loading placeholder with the same shape.
  static const Widget skeleton = ProductCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final secondary = secondaryPrice;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.cardAll,
        border: Border.all(color: colors.border),
        boxShadow: context.elevation.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: AppRadii.cardAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.s12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductThumb(name: name, tintIndex: tintIndex, image: image),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: typo.bodyStrong,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (code != null)
                        Text(
                          code!,
                          style: typo.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: AppSpacing.s8),
                      Wrap(
                        spacing: AppSpacing.s8,
                        runSpacing: AppSpacing.s4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PriceText(price, original: originalPrice),
                          if (secondary != null)
                            PriceText(
                              secondary,
                              size: PriceSize.small,
                              color: colors.muted,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      StockBadge(level: stockLevel, quantity: stockQuantity),
                    ],
                  ),
                ),
                if (onAdd != null) ...[
                  const SizedBox(width: AppSpacing.s8),
                  _AddButton(
                    onPressed: stockLevel == StockLevel.out ? null : onAdd,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const new({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onPressed != null;
    return IconButton(
      onPressed: onPressed,
      tooltip: context.l10n.addToInvoice,
      constraints: const BoxConstraints.tightFor(
        width: AppSpacing.minTouchTarget,
        height: AppSpacing.minTouchTarget,
      ),
      style: IconButton.styleFrom(
        backgroundColor: enabled ? colors.primaryTint : colors.surfaceAlt,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.thumbAll),
      ),
      icon: Icon(
        Icons.add_rounded,
        color: enabled ? colors.primaryStrong : colors.muted,
      ),
    );
  }
}
