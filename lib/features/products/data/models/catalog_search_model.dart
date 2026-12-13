import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_search_model.freezed.dart';

/// What the catalog screen searches for: text, a main category and one of
/// its subcategories, a manufacturer, low stock, and the page (from 1).
@freezed
abstract class CatalogSearchModel with _$CatalogSearchModel {
  const factory({
    @Default('') String text,
    int? mainCategoryId,
    int? subcategoryId,
    String? manufacturer,
    @Default(false) bool lowStock,
    @Default(1) int page,
  }) = _CatalogSearchModel;

  const new _();

  /// Filters in use, for the badge on the filter button. The text and the
  /// page are not filters; a subcategory counts with its main category.
  int get activeFilterCount =>
      (mainCategoryId == null ? 0 : 1) +
      (manufacturer == null ? 0 : 1) +
      (lowStock ? 1 : 0);

  /// The same search with no filters.
  CatalogSearchModel withoutFilters() => CatalogSearchModel(text: text);

  /// The `GET /products` query: the subcategory when one is chosen,
  /// otherwise the main category (which includes its subcategories).
  ProductsQueryRequest toRequest() => ProductsQueryRequest(
    search: text.trim().isEmpty ? null : text.trim(),
    categoryId: subcategoryId ?? mainCategoryId,
    manufacturer: manufacturer,
    lowStock: lowStock,
    page: page,
  );
}
