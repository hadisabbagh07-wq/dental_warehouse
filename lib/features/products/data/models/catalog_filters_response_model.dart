import 'package:dental_warehouse/features/products/data/models/brand_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/category_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_filters_response_model.freezed.dart';
part 'catalog_filters_response_model.g.dart';

@freezed
abstract class CategoryResponseModel with _$CategoryResponseModel {
  const factory({required int id, required String name, @Default(0) int tint}) =
      _CategoryResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$CategoryResponseModelFromJson(json);
}

@freezed
abstract class BrandResponseModel with _$BrandResponseModel {
  const factory({required int id, required String name}) = _BrandResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$BrandResponseModelFromJson(json);
}

/// Response of `GET /catalog/filters`: `{ categories: [...], brands: [...] }`.
@freezed
abstract class CatalogFiltersResponseModel with _$CatalogFiltersResponseModel {
  const factory({
    required List<CategoryResponseModel> categories,
    required List<BrandResponseModel> brands,
  }) = _CatalogFiltersResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$CatalogFiltersResponseModelFromJson(json);

  factory fromFilters(CatalogFiltersModel f) => CatalogFiltersResponseModel(
    categories: [
      for (final c in f.categories)
        CategoryResponseModel(id: c.id.value, name: c.name, tint: c.tintIndex),
    ],
    brands: [
      for (final b in f.brands)
        BrandResponseModel(id: b.id.value, name: b.name),
    ],
  );

  /// Entries with a bad id or a blank name are skipped rather than failing
  /// the whole list: one bad category must not hide the catalog filters.
  /// A negative tint becomes 0 (the thumbnail picks its colour modulo).
  CatalogFiltersModel toFilters() => CatalogFiltersModel(
    categories: [
      for (final c in categories)
        if (c.id > 0 && c.name.trim().isNotEmpty)
          CategoryModel(
            id: CategoryId(c.id),
            name: c.name.trim(),
            tintIndex: c.tint < 0 ? 0 : c.tint,
          ),
    ],
    brands: [
      for (final b in brands)
        if (b.id > 0 && b.name.trim().isNotEmpty)
          BrandModel(id: BrandId(b.id), name: b.name.trim()),
    ],
  );
}
