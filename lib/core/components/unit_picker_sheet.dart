import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/price_not_set_text.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// What [showUnitPicker] offers: the units of one product, their price and
/// whether the stock holds them.
@immutable
final class UnitChoice {
  const new({
    required this.name,
    required this.units,
    required this.labels,
    required this.available,
    this.breakdown = const [],
    this.quantity = 1,
    this.tier,
    this.selected,
    this.switching = false,
  });

  /// Adding one of [product] to the sale.
  new ofProduct(ProductModel product, {int? selected})
    : this(
        name: product.name,
        units: product.units,
        labels: product.priceLabels,
        available: product.stockQuantity,
        breakdown: product.stockBreakdown,
        selected: selected,
      );

  final String name;
  final List<ProductUnitModel> units;
  final PriceNames labels;

  /// Base units that can still be sold.
  final int available;
  final List<StockPartModel> breakdown;

  /// How many of the unit are sold.
  final int quantity;

  /// The price a line keeps. Null: a new line, on the first price there is.
  final PriceTier? tier;

  /// `units[].id` to start on; null: the base unit.
  final int? selected;

  /// A line changes its unit; false: a new line.
  final bool switching;

  PriceTier? tierOf(ProductUnitModel unit) => tier == null
      ? unit.startTier
      : unit.missingPrices.contains(tier)
      ? null
      : tier;

  bool inStock(ProductUnitModel unit) => unit.factor * quantity <= available;

  bool canChoose(ProductUnitModel unit) =>
      tierOf(unit) != null && inStock(unit);

  /// The chosen or base unit when it can be sold, else the first that can.
  ProductUnitModel? get start {
    bool wanted(ProductUnitModel u) =>
        selected == null ? u.isBase : u.id == selected;
    final able = units.where(canChoose);
    return able.where(wanted).firstOrNull ?? able.firstOrNull;
  }
}

/// "اختر الوحدة": the piece, the box or the carton. Null when closed
/// without a choice.
Future<ProductUnitModel?> showUnitPicker(
  BuildContext context,
  UnitChoice choice, {
  required Currency currency,
}) => showAppSheet<ProductUnitModel>(
  context: context,
  builder: (_) => UnitPickerSheet(choice: choice, currency: currency),
);

class UnitPickerSheet extends StatefulWidget {
  const new({required this.choice, required this.currency, super.key});

  final UnitChoice choice;
  final Currency currency;

  @override
  State<UnitPickerSheet> createState() => _UnitPickerSheetState();
}

class _UnitPickerSheetState extends State<UnitPickerSheet> {
  late ProductUnitModel? _chosen = widget.choice.start;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = context.typo.label.copyWith(color: context.colors.muted);
    final choice = widget.choice;
    final base = choice.units.where((u) => u.isBase).firstOrNull;
    final stock = l10n.stockParts(choice.breakdown);
    final chosen = _chosen;
    return AppBottomSheet(
      title: l10n.unitChooseTitle,
      actions: [
        AppButton(
          label: choice.switching ? l10n.unitUse : l10n.photoAddToSale,
          expand: true,
          onPressed: chosen == null
              ? null
              : () => Navigator.of(context).pop(chosen),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(choice.name, style: muted),
          if (stock != null) Text(l10n.unitStock(stock), style: muted),
          for (final unit in choice.units) ...[
            const SizedBox(height: KSpacing.s8),
            _UnitRow(
              unit: unit,
              base: base,
              choice: choice,
              currency: widget.currency,
              selected: unit.id == chosen?.id,
              onTap: choice.canChoose(unit)
                  ? () => setState(() => _chosen = unit)
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _UnitRow extends StatelessWidget {
  const new({
    required this.unit,
    required this.base,
    required this.choice,
    required this.currency,
    required this.selected,
    required this.onTap,
  });

  final ProductUnitModel unit;
  final ProductUnitModel? base;
  final UnitChoice choice;
  final Currency currency;
  final bool selected;

  /// Null: it cannot be sold now; the row says why.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final enabled = onTap != null;
    final muted = typo.label.copyWith(color: colors.muted);
    final tier = choice.tierOf(unit);
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? colors.primaryTint : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(
            color: selected ? colors.primary : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s12),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? colors.primaryStrong : colors.muted,
                ),
                const SizedBox(width: KSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unit.name,
                        style: typo.bodyStrong.copyWith(
                          color: enabled ? colors.ink : colors.muted,
                        ),
                      ),
                      if (!unit.isBase)
                        Text(
                          l10n.unitEquals(
                            l10n.quantityIn(base?.name, unit.factor),
                          ),
                          style: muted,
                        ),
                      if (tier != null && !choice.inStock(unit))
                        Text(
                          l10n.unitNotEnough,
                          style: typo.label.copyWith(
                            color: colors.onDangerTint,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: KSpacing.s8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      l10n.tierShort(
                        choice.labels,
                        tier ?? choice.tier ?? PriceTier.first,
                      ),
                      style: muted,
                    ),
                    if (tier == null)
                      const PriceNotSetText()
                    else
                      PriceText.value(
                        unit.prices.of(tier).inCurrency(currency),
                        size: PriceSize.small,
                        color: enabled ? colors.ink : colors.muted,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
