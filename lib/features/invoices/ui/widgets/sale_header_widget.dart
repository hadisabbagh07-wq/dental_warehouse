import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// Top of the sale: the invoice currency (SYP preselected), the price tier
/// and the customer ("زبون نقدي" until one is picked).
class SaleHeaderWidget extends StatelessWidget {
  const new({
    required this.currency,
    required this.tier,
    required this.customer,
    required this.onCurrency,
    required this.onTier,
    this.onCustomer,
    super.key,
  });

  final Currency currency;
  final PriceTier tier;
  final InvoiceCustomerModel? customer;
  final ValueChanged<Currency> onCurrency;
  final ValueChanged<PriceTier> onTier;

  /// Picks a customer; null shows the chip without an action.
  final VoidCallback? onCustomer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final label = context.typo.label.copyWith(color: colors.muted);
    Widget labelled(String text, Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: label),
        const SizedBox(height: KSpacing.s4),
        child,
      ],
    );
    final name = customer?.name ?? l10n.walkInCustomer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: labelled(
                l10n.saleCurrencyLabel,
                CurrencyToggle(selected: currency, onChanged: onCurrency),
              ),
            ),
            const SizedBox(width: KSpacing.s12),
            Expanded(
              child: labelled(
                l10n.salePriceTierLabel,
                SegmentedSwitch<PriceTier>(
                  selected: tier,
                  onChanged: onTier,
                  options: [
                    SegmentOption(
                      value: PriceTier.retail,
                      label: l10n.retailPriceShort,
                    ),
                    SegmentOption(
                      value: PriceTier.student,
                      label: l10n.studentPriceShort,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: KSpacing.s12),
        Semantics(
          button: onCustomer != null,
          label: '${l10n.saleCustomerLabel}: $name',
          excludeSemantics: true,
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: KRadii.pillAll,
              side: BorderSide(color: colors.border),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onCustomer,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: KSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: KSpacing.s16,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        customer == null
                            ? Icons.person_outline_rounded
                            : Icons.person_rounded,
                        color: colors.primary,
                      ),
                      const SizedBox(width: KSpacing.s8),
                      Text(l10n.saleCustomerLabel, style: label),
                      const SizedBox(width: KSpacing.s8),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typo.bodyStrong.copyWith(
                            color: colors.ink,
                          ),
                        ),
                      ),
                      if (onCustomer != null)
                        Icon(Icons.chevron_right_rounded, color: colors.muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
