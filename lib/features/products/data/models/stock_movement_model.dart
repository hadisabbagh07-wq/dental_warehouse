import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'stock_movement_model.g.dart';

/// The answer of `POST /products/{id}/stock`: the movement, of which the app
/// reads only the product's new quantity.
@immutable
@JsonSerializable(checked: true, createToJson: false)
final class StockMovementModel {
  const new({required this.product});

  factory fromJson(Map<String, Object?> json) =>
      _$StockMovementModelFromJson(json);

  final MovedProductModel product;
}

@immutable
@JsonSerializable(
  fieldRename: FieldRename.snake,
  checked: true,
  createToJson: false,
)
final class MovedProductModel {
  const new({required this.stockQuantity});

  factory fromJson(Map<String, Object?> json) =>
      _$MovedProductModelFromJson(json);

  final int stockQuantity;
}
