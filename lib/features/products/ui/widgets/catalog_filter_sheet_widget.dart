import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the filter sheet on [current]. Resolves to the chosen filters
/// ("عرض النتائج"), no filters ("مسح الفلاتر"), or null when dismissed.
Future<CatalogQueryModel?> showCatalogFilterSheet({
  required BuildContext context,
  required CatalogFiltersModel options,
  required CatalogQueryModel current,
}) => showAppBottomSheet<CatalogQueryModel>(
  context: context,
  title: context.l10n.filtersAction,
  child: CatalogFilterSheetWidget(options: options, initial: current),
);

/// The filter choices, with "عرض النتائج" and "مسح الفلاتر" at the end.
/// Keeps its own draft until the user applies it.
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

  Set<T> _toggle<T>(Set<T> set, T value) =>
      set.contains(value) ? ({...set}..remove(value)) : {...set, value};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: KSpacing.s16);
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
          onToggled: (id) => setState(
            () => _draft = _draft.copyWith(
              categories: _toggle(_draft.categories, id),
            ),
          ),
        ),
        gap,
        MultiChoiceChips<BrandId>(
          label: l10n.filterBrands,
          options: [
            for (final b in widget.options.brands) (value: b.id, label: b.name),
          ],
          selected: _draft.brands,
          onToggled: (id) => setState(
            () => _draft = _draft.copyWith(brands: _toggle(_draft.brands, id)),
          ),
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
          onToggled: (s) => setState(
            () => _draft = _draft.copyWith(stock: _toggle(_draft.stock, s)),
          ),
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
          onSelected: (b) =>
              setState(() => _draft = _draft.copyWith(barcode: b)),
        ),
        const SizedBox(height: KSpacing.s24),
        AppButton(
          label: l10n.showResults,
          icon: Icons.check_rounded,
          expand: true,
          onPressed: () => Navigator.pop(context, _draft),
        ),
        const SizedBox(height: KSpacing.s8),
        AppButton(
          label: l10n.clearFilters,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: _draft.activeFilterCount == 0
              ? null
              : () => Navigator.pop(context, _draft.withoutFilters()),
        ),
      ],
    );
  }
}
