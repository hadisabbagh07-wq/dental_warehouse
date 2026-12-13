import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_options_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the filter sheet on [current]. Resolves to the chosen filters
/// (the primary button, which shows the live count), or null when
/// dismissed.
Future<CatalogSearchModel?> showCatalogFilterSheet({
  required BuildContext context,
  required CatalogOptionsModel options,
  required CatalogSearchModel current,
}) => showAppSheet<CatalogSearchModel>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => sl<FilterCountCubit>()..count(current),
    child: CatalogFilterSheetWidget(options: options, initial: current),
  ),
);

/// The filter choices, with a sticky footer: "عرض 24 منتجاً" (the live
/// count of the draft) and "مسح الكل" (unselects every filter in the
/// sheet). Keeps its own draft until the user applies it. Needs a
/// [FilterCountCubit] above it.
class CatalogFilterSheetWidget extends StatefulWidget {
  const new({required this.options, required this.initial, super.key});

  final CatalogOptionsModel options;
  final CatalogSearchModel initial;

  @override
  State<CatalogFilterSheetWidget> createState() =>
      _CatalogFilterSheetWidgetState();
}

class _CatalogFilterSheetWidgetState extends State<CatalogFilterSheetWidget> {
  late CatalogSearchModel _draft = widget.initial;

  void _change(CatalogSearchModel next) {
    setState(() => _draft = next);
    context.read<FilterCountCubit>().count(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: KSpacing.s16);
    final count = context.watch<FilterCountCubit>().state;
    final shown = switch (count) {
      FilterCountCounted(:final total) => total,
      FilterCountCounting(:final last) => last,
      _ => null,
    };
    return AppBottomSheet(
      title: l10n.filtersAction,
      actions: [
        AppButton(
          label: shown == null
              ? l10n.showResults
              : l10n.showResultsCount(shown),
          icon: Icons.check_rounded,
          expand: true,
          // Nothing to show: applying would only lead to "no results".
          onPressed: shown == 0 && count is FilterCountCounted
              ? null
              : () => Navigator.pop(context, _draft),
        ),
        AppButton(
          label: l10n.clearAllFilters,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: _draft.activeFilterCount == 0
              ? null
              : () => _change(_draft.withoutFilters()),
        ),
      ],
      child: _choices(context, gap),
    );
  }

  Widget _choices(BuildContext context, Widget gap) {
    final l10n = context.l10n;
    final options = widget.options;
    final subcategories = options.subcategoriesOf(_draft.mainCategoryId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ChoiceChips<int?>(
          label: l10n.filterMainCategory,
          options: [
            (value: null, label: l10n.allCategories),
            for (final c in options.categories) (value: c.id, label: c.name),
          ],
          selected: _draft.mainCategoryId,
          onSelected: (id) =>
              _change(_draft.copyWith(mainCategoryId: id, subcategoryId: null)),
        ),
        if (subcategories.isNotEmpty) ...[
          gap,
          ChoiceChips<int?>(
            label: l10n.filterSubcategory,
            options: [
              (value: null, label: l10n.allSubcategories),
              for (final c in subcategories) (value: c.id, label: c.name),
            ],
            selected: _draft.subcategoryId,
            onSelected: (id) => _change(_draft.copyWith(subcategoryId: id)),
          ),
        ],
        if (options.manufacturers.isNotEmpty) ...[
          gap,
          ChoiceChips<String?>(
            label: l10n.filterManufacturer,
            options: [
              (value: null, label: l10n.anyManufacturer),
              for (final m in options.manufacturers) (value: m, label: m),
            ],
            selected: _draft.manufacturer,
            onSelected: (m) => _change(_draft.copyWith(manufacturer: m)),
          ),
        ],
        gap,
        ChoiceChips<bool>(
          label: l10n.filterStock,
          options: [
            (value: false, label: l10n.stockFilterAny),
            (value: true, label: l10n.stockFilterLowOrOut),
          ],
          selected: _draft.lowStock,
          onSelected: (low) => _change(_draft.copyWith(lowStock: low)),
        ),
      ],
    );
  }
}
