import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:material_ui/material_ui.dart';

/// "الكل" plus one chip per price tier, scrolling sideways.
/// [selected] is the chosen tier, or null for all.
class CustomerPriceTierChipsWidget extends StatelessWidget {
  const new({required this.selected, required this.onSelected, super.key});

  final PriceTier? selected;
  final ValueChanged<PriceTier?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox(
      height: KSpacing.minTouchTarget,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KSpacing.s16,
        ),
        children: [
          SelectChip(
            label: l10n.allRoles,
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final tier in PriceTier.values) ...[
            const SizedBox(width: KSpacing.s8),
            SelectChip(
              label: l10n.tierGeneric(tier),
              selected: tier == selected,
              onTap: () => onSelected(tier),
            ),
          ],
        ],
      ),
    );
  }
}
