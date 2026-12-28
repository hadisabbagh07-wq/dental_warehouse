import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'product_unit_model.g.dart';

/// One packaging unit of a product (`units[]`, v15): the piece, the box of
/// 10... The base unit (factor 1) shares the product's own barcode. Prices
/// and the cost of a unit are not read yet: the app sells the base unit.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class ProductUnitModel {
  const new({
    required this.unitId,
    required this.name,
    required this.factor,
    this.isBase = false,
    this.barcode,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ProductUnitModelFromJson(json);

  /// The unit of measure (`GET /units`), once per product.
  final int unitId;
  final String name;

  /// How many base units it holds.
  final int factor;
  final bool isBase;
  final String? barcode;

  Map<String, Object?> toJson() => _$ProductUnitModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is ProductUnitModel &&
      other.unitId == unitId &&
      other.name == name &&
      other.factor == factor &&
      other.isBase == isBase &&
      other.barcode == barcode;

  @override
  int get hashCode => Object.hash(unitId, name, factor, isBase, barcode);
}

/// One part of `stock_breakdown`: the stock in units, biggest first, as the
/// server splits it (43 pieces: 1 carton, 3 pieces).
@immutable
@JsonSerializable(checked: true)
final class StockPartModel {
  const new({required this.name, required this.qty});

  factory fromJson(Map<String, Object?> json) => _$StockPartModelFromJson(json);

  final String name;
  final int qty;

  Map<String, Object?> toJson() => _$StockPartModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is StockPartModel && other.name == name && other.qty == qty;

  @override
  int get hashCode => Object.hash(name, qty);
}
