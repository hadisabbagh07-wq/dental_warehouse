import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/products/data/models/category_model.dart';
import 'package:material_ui/material_ui.dart';

/// "الكل" plus one chip per category, scrolling sideways. [selected] is
/// the single chosen category, or null for all.
class CategoryChipsBarWidget extends StatelessWidget {
  const new({
    required this.categories,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<CategoryModel> categories;
  final CategoryId? selected;
  final ValueChanged<CategoryId?> onSelected;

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
