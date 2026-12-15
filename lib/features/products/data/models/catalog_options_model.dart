import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:meta/meta.dart';

/// What the catalog can be filtered by: the category tree and the
/// manufacturers (from the cached catalog until Laravel lists them).
@immutable
final class CatalogOptionsModel {
  const new({required this.categories, this.manufacturers = const []});

  final List<CategoryTreeModel> categories;
  final List<String> manufacturers;

  /// The subcategories of [mainId], or none.
  List<CategoryTreeModel> subcategoriesOf(int? mainId) =>
      categories.where((c) => c.id == mainId).firstOrNull?.subcategories ??
      const [];

  CatalogOptionsModel withManufacturers(List<String> names) =>
      CatalogOptionsModel(categories: categories, manufacturers: names);
}
