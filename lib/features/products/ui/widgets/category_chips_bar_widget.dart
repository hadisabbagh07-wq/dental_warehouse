import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// "الكل" plus one chip per category, scrolling sideways: the main
/// categories, or the subcategories of the chosen one.
/// [selected] is the chosen id, or null for all. The row scrolls to it, so
/// a choice made in the filter sheet is never out of sight.
class CategoryChipsBarWidget extends StatefulWidget {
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
  State<CategoryChipsBarWidget> createState() => _CategoryChipsBarWidgetState();
}

class _CategoryChipsBarWidgetState extends State<CategoryChipsBarWidget> {
  final GlobalKey _selectedChip = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.selected != null) _showSelected();
  }

  @override
  void didUpdateWidget(CategoryChipsBarWidget old) {
    super.didUpdateWidget(old);
    if (widget.selected != old.selected) _showSelected();
  }

  /// Scrolls only as far as needed: a chip already in sight does not move.
  /// The edge of the next chip stays in sight too, so the row still looks
  /// like it scrolls.
  void _showSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedChip.currentContext?.findRenderObject();
      if (chip is! RenderBox || !chip.attached) return;
      const peek = EdgeInsets.symmetric(horizontal: KSpacing.s32);
      chip.showOnScreen(rect: peek.inflateRect(Offset.zero & chip.size));
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: KSpacing.minTouchTarget,
    child: ListView(
      scrollDirection: Axis.horizontal,
      // Chips out of sight are built too, so the row can scroll to one.
      scrollCacheExtent: const ScrollCacheExtent.viewport(10),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: KSpacing.s16),
      children: [
        _chip(null, context.l10n.allCategories),
        for (final c in widget.categories) ...[
          const SizedBox(width: KSpacing.s8),
          _chip(c.id, c.name),
        ],
      ],
    ),
  );

  Widget _chip(int? id, String label) {
    final selected = id == widget.selected;
    return KeyedSubtree(
      key: selected ? _selectedChip : ValueKey(id),
      child: SelectChip(
        label: label,
        selected: selected,
        onTap: () => widget.onSelected(id),
      ),
    );
  }
}
