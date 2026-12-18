import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_type_badge_widget.dart';
import 'package:material_ui/material_ui.dart';

/// "الكل" plus one chip per customer type, scrolling sideways.
/// [selected] is the chosen type, or null for all.
class CustomerTypeChipsWidget extends StatelessWidget {
  const new({required this.selected, required this.onSelected, super.key});

  final CustomerType? selected;
  final ValueChanged<CustomerType?> onSelected;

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
          for (final type in CustomerType.values) ...[
            const SizedBox(width: KSpacing.s8),
            SelectChip(
              label: l10n.customerType(type),
              selected: type == selected,
              onTap: () => onSelected(type),
            ),
          ],
        ],
      ),
    );
  }
}
