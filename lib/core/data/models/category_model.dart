import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'category_model.g.dart';

/// The `category` object inside a product (docs/api_contract.md):
/// `{id, key, name, parent: {id, key, name} | null}`. The six main
/// categories have a fixed [key]; subcategories have `key: null`.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class CategoryModel {
  const new({
    required this.id,
    required this.name,
    this.key,
    this.parent,
    this.firstPriceLabel,
    this.secondPriceLabel,
  });

  factory fromJson(Map<String, Object?> json) => _$CategoryModelFromJson(json);

  final int id;

  /// `human | labs | dental | pharmacists | braces | medical_devices` on a
  /// main category; null on a subcategory or a main category created later.
  final String? key;
  final String name;

  /// Null for a main category.
  final CategoryModel? parent;

  /// The server's names for the two prices (target contract); null uses
  /// the parent's, then the built-in table.
  final String? firstPriceLabel;
  final String? secondPriceLabel;

  /// The main category: the parent, or this category when it has none.
  int get mainCategoryId => parent?.id ?? id;

  /// `key ?? parent.key`.
  String? get mainKey => mainCategoryKey(key: key, parentKey: parent?.key);

  /// What this category itself calls the two prices.
  CategoryPriceLabels get serverPriceLabels =>
      (first: firstPriceLabel, second: secondPriceLabel);

  /// The names of the product's two prices: the server's, else
  /// `KPriceLabels`.
  PriceNames get priceLabels => priceLabelsFor(
    key: key,
    parentKey: parent?.key,
    table: KPriceLabels.byMainKey,
    own: serverPriceLabels,
    parent: parent?.serverPriceLabels,
  );

  Map<String, Object?> toJson() => _$CategoryModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is CategoryModel &&
      other.id == id &&
      other.key == key &&
      other.name == name &&
      other.parent == parent &&
      other.serverPriceLabels == serverPriceLabels;

  @override
  int get hashCode => Object.hash(id, key, name, parent, serverPriceLabels);

  @override
  String toString() => 'CategoryModel($id, $key, $name, parent: ${parent?.id})';
}
