import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_not_set_text.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "الوحدات" on the details page: the base unit, then each bigger one with
/// what it holds and its prices (the base unit's are the product's, above).
class ProductUnitsCardWidget extends StatelessWidget {
  const new({
    required this.product,
    required this.currency,
    required this.canEdit,
    required this.onEdit,
    super.key,
  });

  final ProductModel product;
  final Currency currency;

  /// An admin has "تعديل الوحدات".
  final bool canEdit;

  /// Null while offline.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final base = product.baseUnit;
    final muted = typo.label.copyWith(color: colors.muted);
    final strong = typo.bodyStrong.copyWith(color: colors.ink);
    return InfoCard(
      title: l10n.unitsSection,
      children: [
        if (base == null)
          Text(l10n.unitsNone, style: muted)
        else
          Row(
            children: [
              Expanded(child: Text(base.name, style: strong)),
              Text(l10n.unitBaseLabel, style: muted),
            ],
          ),
        for (final unit in product.extraUnits) ...[
          Divider(color: colors.border),
          Row(
            children: [
              Expanded(child: Text(unit.name, style: strong)),
              Text(
                l10n.unitEquals(l10n.quantityIn(base?.name, unit.factor)),
                style: muted,
              ),
            ],
          ),
          for (final tier in PriceTier.values)
            MergeSemantics(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tierShort(product.priceLabels, tier),
                      style: muted,
                    ),
                  ),
                  if (unit.priceOf(tier) case final price?)
                    PriceText.value(
                      price.inCurrency(currency),
                      size: PriceSize.small,
                      color: colors.ink,
                    )
                  else
                    const PriceNotSetText(),
                ],
              ),
            ),
        ],
        if (canEdit) ...[
          const SizedBox(height: KSpacing.s4),
          AppButton(
            label: base == null ? l10n.unitsAdd : l10n.unitsEdit,
            icon: Icons.inventory_2_outlined,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: onEdit,
          ),
        ],
      ],
    );
  }
}
