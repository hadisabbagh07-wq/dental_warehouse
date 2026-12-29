import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/price_not_set_text.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// A product row in lists and search results.
///
/// Everything it shows is decided by the caller (price tier, stock level);
/// the card only lays it out. [onAdd] shows a "+" button, disabled when the
/// product is out of stock or [canAdd] is false; [action] goes at the bottom
/// end instead, beside the stock badge.
class ProductCard extends StatelessWidget {
  const new({
    required this.name,
    required this.stockLevel,
    required this.tintIndex,
    this.code,
    this.price,
    this.tierPrices,
    this.originalPrice,
    this.secondaryPrice,
    this.priceLabel,
    this.otherTier,
    this.stockQuantity,
    this.stockAmount,
    this.image,
    this.onTap,
    this.onAdd,
    this.action,
    this.canAdd = true,
    super.key,
  }) : assert(onAdd == null || action == null, 'one way to add'),
       assert(
         price != null || tierPrices != null,
         'a card shows a price or tier prices',
       );

  final String name;

  /// Shown under the name, for example "CMP-014".
  final String? code;
  final Money? price;

  /// Server prices with their tier names, shown side by side; the first in
  /// the price colour. A null value is a price not set yet ("غير محدد").
  /// Used instead of [price] by the catalog.
  final List<({String label, MoneyValue? value})>? tierPrices;

  /// Set when the price was overridden; shown struck through.
  final Money? originalPrice;

  /// The same price in the other currency, shown small.
  final Money? secondaryPrice;

  /// Names the tier of [price] (for example "مفرق"), shown above it.
  final String? priceLabel;

  /// A second price tier beside [price] (for example the student price).
  final ({String label, Money price})? otherTier;
  final StockLevel stockLevel;
  final int? stockQuantity;

  /// The stock in units ("4 علب و3 قطع"), instead of [stockQuantity]. When
  /// [action] does not fit beside it, it goes under it.
  final String? stockAmount;
  final int tintIndex;
  final ImageProvider? image;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;
  final Widget? action;
  final bool canAdd;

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
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
        boxShadow: context.elevation.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: KRadii.cardAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s12),
            child: _withAction(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProductThumb(name: name, tintIndex: tintIndex, image: image),
                  const SizedBox(width: KSpacing.s12),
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
                        const SizedBox(height: KSpacing.s8),
                        Wrap(
                          spacing: KSpacing.s8,
                          runSpacing: KSpacing.s4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (tierPrices case final tiers?)
                              for (final (i, t) in tiers.indexed)
                                _TierPrice(
                                  label: t.label,
                                  child: switch (t.value) {
                                    final value? => PriceText.value(
                                      value,
                                      color: i == 0 ? null : colors.ink,
                                    ),
                                    null => const PriceNotSetText(),
                                  },
                                )
                            else if (price case final price?)
                              if (priceLabel case final label?)
                                _TierPrice(
                                  label: label,
                                  child: PriceText(
                                    price,
                                    original: originalPrice,
                                  ),
                                )
                              else
                                PriceText(price, original: originalPrice),
                            if (otherTier case (:final label, :final price))
                              _TierPrice(
                                label: label,
                                child: PriceText(price, color: colors.ink),
                              ),
                            if (secondary != null)
                              PriceText(
                                secondary,
                                size: PriceSize.small,
                                color: colors.muted,
                              ),
                          ],
                        ),
                        if (action == null) ...[
                          const SizedBox(height: KSpacing.s8),
                          _badge,
                        ],
                      ],
                    ),
                  ),
                  if (onAdd != null) ...[
                    const SizedBox(width: KSpacing.s8),
                    AddButton(
                      onPressed: stockLevel == StockLevel.out || !canAdd
                          ? null
                          : onAdd,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget get _badge => StockBadge(
    level: stockLevel,
    quantity: stockQuantity,
    amount: stockAmount,
  );

  Widget _withAction(Widget row) {
    final action = this.action;
    if (action == null) return row;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        const SizedBox(height: KSpacing.s4),
        if (stockAmount != null)
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            overflowSpacing: KSpacing.s4,
            children: [_badge, action],
          )
        else
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _badge,
                ),
              ),
              action,
            ],
          ),
      ],
    );
  }
}

class _TierPrice extends StatelessWidget {
  const new({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: context.typo.label.copyWith(color: context.colors.muted),
      ),
      child,
    ],
  );
}
