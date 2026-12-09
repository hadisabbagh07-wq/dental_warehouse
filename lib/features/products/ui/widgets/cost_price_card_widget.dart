import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// The cost (wholesale) price for users with `viewWholesalePrice`, kept
/// apart from the selling prices: a muted grey card, no blue, smaller
/// figures, and **hidden until the eye toggle is pressed**. While hidden
/// the amount is not in the widget tree at all (screen readers included).
class CostPriceCardWidget extends StatelessWidget {
  const new({
    required this.price,
    required this.currency,
    required this.rate,
    required this.visible,
    required this.onToggle,
    super.key,
  });

  final ShownPrice price;
  final Currency currency;
  final ExchangeRate? rate;
  final bool visible;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final amount = priceIn(price.usd, currency, rate);
    final usedRate = amount.currency == Currency.syp ? rate : null;
    return Container(
      padding: const EdgeInsetsDirectional.only(
        start: KSpacing.s16,
        top: KSpacing.s8,
        bottom: KSpacing.s8,
        end: KSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: KRadii.cardAll,
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: KSpacing.s20,
            color: colors.muted,
          ),
          const SizedBox(width: KSpacing.s8),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.wholesalePrice,
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: KSpacing.s4),
                  if (visible) ...[
                    PriceText(amount, color: colors.ink),
                    if (usedRate != null)
                      Text(
                        l10n.rateUsed(const MoneyFormatter().rate(usedRate)),
                        style: typo.label.copyWith(
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ] else
                    Semantics(
                      label: l10n.costPriceHidden,
                      excludeSemantics: true,
                      child: Text(
                        '• • • • • •',
                        style: typo.bodyStrong.copyWith(color: colors.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: visible ? l10n.hideCostPrice : l10n.showCostPrice,
            onPressed: onToggle,
            color: colors.muted,
            icon: Icon(
              visible
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
        ],
      ),
    );
  }
}
