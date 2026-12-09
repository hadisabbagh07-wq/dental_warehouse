import 'package:dental_warehouse/features/products/data/models/brand_model.dart';
import 'package:dental_warehouse/features/products/data/models/category_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_filters_model.freezed.dart';

/// What the catalog can be filtered by: the categories and brands.
@freezed
abstract class CatalogFiltersModel with _$CatalogFiltersModel {
  const factory({
    required List<CategoryModel> categories,
    required List<BrandModel> brands,

    /// Set when this came from the device cache (offline): when it was saved.
    DateTime? cachedAt,
  }) = _CatalogFiltersModel;
}
