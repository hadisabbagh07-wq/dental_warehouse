import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/features/products/data/models/brand_model.dart';
import 'package:dental_warehouse/features/products/data/models/category_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_query_model.freezed.dart';

/// Barcode filter: any product, only with a barcode, only without one.
enum BarcodeFilter { any, has, none }

/// A catalog search: text, filters and page (pages start at 1).
@freezed
abstract class CatalogQueryModel with _$CatalogQueryModel {
  const factory({
    @Default('') String text,
    @Default(<CategoryId>{}) Set<CategoryId> categories,
    @Default(<BrandId>{}) Set<BrandId> brands,
    @Default(<StockStatus>{}) Set<StockStatus> stock,
    @Default(BarcodeFilter.any) BarcodeFilter barcode,
    @Default(1) int page,
  }) = _CatalogQueryModel;

  const new _();

  /// Filters in use, for the badge on the filter button. Search text and
  /// page are not filters.
  int get activeFilterCount =>
      categories.length +
      brands.length +
      stock.length +
      (barcode == BarcodeFilter.any ? 0 : 1);

  /// The same search with no filters.
  CatalogQueryModel withoutFilters() => CatalogQueryModel(text: text);
}
