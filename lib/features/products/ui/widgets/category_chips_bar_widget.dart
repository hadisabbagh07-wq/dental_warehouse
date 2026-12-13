import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// "الكل" plus one chip per main category, scrolling sideways.
/// [selected] is the chosen main category id, or null for all.
class CategoryChipsBarWidget extends StatelessWidget {
  const new({
    required this.categories,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<CategoryTreeModel> categories;
  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: KSpacing.minTouchTarget,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: KSpacing.s16),
      children: [
        SelectChip(
          label: context.l10n.allCategories,
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
        for (final c in categories) ...[
          const SizedBox(width: KSpacing.s8),
          SelectChip(
            label: c.name,
            selected: c.id == selected,
            onTap: () => onSelected(c.id),
          ),
        ],
      ],
    ),
  );
}
