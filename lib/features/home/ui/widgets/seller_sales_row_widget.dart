import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:material_ui/material_ui.dart';

/// One seller's day (admin): name, invoices and pieces, and the revenue in
/// both currencies, [currency] first.
class SellerSalesRowWidget extends StatelessWidget {
  const new({required this.seller, required this.currency, super.key});

  final SellerSalesModel seller;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final other = switch (currency) {
      Currency.syp => Currency.usd,
      Currency.usd => Currency.syp,
    };
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsetsDirectional.all(KSpacing.s12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: KRadii.cardAll,
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    seller.sellerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typo.bodyStrong.copyWith(color: colors.ink),
                  ),
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    '${l10n.salesInvoicesCount(seller.invoicesCount)} · '
                    '${l10n.salesUnitsCount(seller.unitsSold)}',
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: KSpacing.s12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PriceText.value(seller.revenue.inCurrency(currency)),
                const SizedBox(height: KSpacing.s4),
                PriceText.value(
                  seller.revenue.inCurrency(other),
                  size: PriceSize.small,
                  color: colors.muted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
