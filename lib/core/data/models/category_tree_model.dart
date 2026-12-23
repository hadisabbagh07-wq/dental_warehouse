import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'category_tree_model.g.dart';

/// `category` (main) or `subcategory`, as Laravel sends `type`.
@JsonEnum()
enum CategoryType { category, subcategory }

/// One node of `GET /categories?tree=1` (docs/api_contract.md): a main
/// category with its [subcategories]. The catalog filter is two levels.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class CategoryTreeModel {
  const new({
    required this.id,
    required this.name,
    required this.type,
    this.parentId,
    this.description,
    this.sortOrder = 0,
    this.isActive = true,
    this.productsCount = 0,
    this.subcategories = const [],
    this.key,
    this.firstPriceLabel,
    this.secondPriceLabel,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$CategoryTreeModelFromJson(json);

  final int id;
  final String name;
  final CategoryType type;
  final int? parentId;
  final String? description;
  final int sortOrder;
  final bool isActive;

  /// Products placed on this category directly (not its subcategories).
  final int productsCount;
  final List<CategoryTreeModel> subcategories;

  /// The fixed key of a main category (`human`, `dental`, …); null on a
  /// subcategory or a main category created later.
  final String? key;

  /// The server's names for the two prices (target contract); null uses
  /// the parent's, then the built-in table.
  final String? firstPriceLabel;
  final String? secondPriceLabel;

  /// What this category itself calls the two prices.
  CategoryPriceLabels get serverPriceLabels =>
      (first: firstPriceLabel, second: secondPriceLabel);

  Map<String, Object?> toJson() => _$CategoryTreeModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is CategoryTreeModel &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.parentId == parentId &&
      other.isActive == isActive &&
      other.key == key &&
      other.serverPriceLabels == serverPriceLabels &&
      _sameList(other.subcategories, subcategories);

  @override
  int get hashCode =>
      Object.hash(id, name, type, parentId, Object.hashAll(subcategories));

  static bool _sameList(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
