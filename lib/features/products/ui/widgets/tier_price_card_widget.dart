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

/// One selling price (retail or student) on the details page, in the
/// chosen [currency]. An SYP price names the rate it was converted with.
/// The cost price has its own muted, hidden-by-default `CostPriceCardWidget`.
class TierPriceCardWidget extends StatelessWidget {
  const new({
    required this.price,
    required this.currency,
    required this.rate,
    super.key,
  });

  final ShownPrice price;
  final Currency currency;
  final ExchangeRate? rate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final amount = priceIn(price.usd, currency, rate);
    final usedRate = amount.currency == Currency.syp ? rate : null;
    final label = switch (price.tier) {
      PriceTier.retail => l10n.retailPrice,
      PriceTier.student => l10n.studentPrice,
      PriceTier.wholesale => l10n.wholesalePrice,
    };
    return Container(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: MergeSemantics(
        // Label and price share a line; at large text sizes the price
        // wraps below the label instead of squeezing it.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: KSpacing.s12,
          runSpacing: KSpacing.s8,
          children: [
            Text(label, style: typo.bodyStrong.copyWith(color: colors.ink)),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PriceText(amount, size: PriceSize.large),
                if (usedRate != null) ...[
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    l10n.rateUsed(const MoneyFormatter().rate(usedRate)),
                    style: typo.label.copyWith(
                      color: colors.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
