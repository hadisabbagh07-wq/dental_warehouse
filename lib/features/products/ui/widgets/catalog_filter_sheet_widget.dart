import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the filter sheet on [current]. Resolves to the chosen filters
/// (the primary button, which shows the live count), or null when
/// dismissed.
Future<CatalogQueryModel?> showCatalogFilterSheet({
  required BuildContext context,
  required CatalogFiltersModel options,
  required CatalogQueryModel current,
}) => showAppSheet<CatalogQueryModel>(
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

  final CatalogFiltersModel options;
  final CatalogQueryModel initial;

  @override
  State<CatalogFilterSheetWidget> createState() =>
      _CatalogFilterSheetWidgetState();
}

class _CatalogFilterSheetWidgetState extends State<CatalogFilterSheetWidget> {
  late CatalogQueryModel _draft = widget.initial;

  void _change(CatalogQueryModel next) {
    setState(() => _draft = next);
    context.read<FilterCountCubit>().count(next);
  }

  Set<T> _toggle<T>(Set<T> set, T value) =>
      set.contains(value) ? ({...set}..remove(value)) : {...set, value};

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MultiChoiceChips<CategoryId>(
          label: l10n.filterCategories,
          options: [
            for (final c in widget.options.categories)
              (value: c.id, label: c.name),
          ],
          selected: _draft.categories,
          onToggled: (id) => _change(
            _draft.copyWith(categories: _toggle(_draft.categories, id)),
          ),
        ),
        gap,
        MultiChoiceChips<BrandId>(
          label: l10n.filterBrands,
          options: [
            for (final b in widget.options.brands) (value: b.id, label: b.name),
          ],
          selected: _draft.brands,
          onToggled: (id) =>
              _change(_draft.copyWith(brands: _toggle(_draft.brands, id))),
        ),
        gap,
        MultiChoiceChips<StockStatus>(
          label: l10n.filterStock,
          options: [
            (value: StockStatus.inStock, label: l10n.stockFilterIn),
            (value: StockStatus.low, label: l10n.stockFilterLow),
            (value: StockStatus.out, label: l10n.stockFilterOut),
          ],
          selected: _draft.stock,
          onToggled: (s) =>
              _change(_draft.copyWith(stock: _toggle(_draft.stock, s))),
        ),
        gap,
        ChoiceChips<BarcodeFilter>(
          label: l10n.filterBarcode,
          options: [
            (value: BarcodeFilter.any, label: l10n.barcodeAny),
            (value: BarcodeFilter.has, label: l10n.barcodeHas),
            (value: BarcodeFilter.none, label: l10n.barcodeNone),
          ],
          selected: _draft.barcode,
          onSelected: (b) => _change(_draft.copyWith(barcode: b)),
        ),
      ],
    );
  }
}
