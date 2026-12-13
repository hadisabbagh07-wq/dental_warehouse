import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'category_model.g.dart';

/// The `category` object inside a product (docs/api_contract.md):
/// `{id, name, parent: {id, name} | null}`. `price_group` is read when
/// Laravel sends it; an unknown value counts as not sent.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class CategoryModel {
  const new({
    required this.id,
    required this.name,
    this.parent,
    this.priceGroup,
  });

  factory fromJson(Map<String, Object?> json) => _$CategoryModelFromJson(json);

  final int id;
  final String name;

  /// Null for a main category.
  final CategoryModel? parent;

  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final PriceGroup? priceGroup;

  /// The main category: the parent, or this category when it has none.
  int get mainCategoryId => parent?.id ?? id;

  /// The group the server sent, on this category or its parent.
  PriceGroup? get sentPriceGroup => priceGroup ?? parent?.priceGroup;

  Map<String, Object?> toJson() => _$CategoryModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is CategoryModel &&
      other.id == id &&
      other.name == name &&
      other.parent == parent &&
      other.priceGroup == priceGroup;

  @override
  int get hashCode => Object.hash(id, name, parent, priceGroup);

  @override
  String toString() => 'CategoryModel($id, $name, parent: ${parent?.id})';
}
