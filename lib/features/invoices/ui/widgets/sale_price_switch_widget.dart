import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// The one price of the whole sale (a server before v14), named by the
/// categories of its lines: "طبيب" / "طالب", or "طبيب / صيدلي" when they are mixed. Not used
/// when the server prices each line (`InvoiceModel.hasLinePrices`): each
/// line then has its own switch.
class SalePriceSwitchWidget extends StatelessWidget {
  const new({
    required this.items,
    required this.tier,
    required this.onTier,
    super.key,
  });

  final List<InvoiceItemModel> items;
  final PriceTier tier;

  /// Null shows it disabled (offline, or a change on its way).
  final ValueChanged<PriceTier>? onTier;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sets = {for (final i in items) i.priceLabels};
    final onTier = this.onTier;
    return Semantics(
      container: true,
      label: l10n.salePriceUsed(l10n.tierNames(sets, tier)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.salePriceTierLabel,
            style: context.typo.label.copyWith(color: context.colors.muted),
          ),
          const SizedBox(height: KSpacing.s4),
          SegmentedSwitch<PriceTier>(
            selected: tier,
            onChanged: onTier == null
                ? null
                : (t) {
                    if (t != tier) onTier(t);
                  },
            options: [
              for (final t in PriceTier.values)
                SegmentOption(value: t, label: l10n.tierNames(sets, t)),
            ],
          ),
        ],
      ),
    );
  }
}
