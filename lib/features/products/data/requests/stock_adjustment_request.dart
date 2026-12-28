import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'stock_adjustment_request.g.dart';

/// `POST /products/{id}/stock` for a counted stock: [quantity] is the signed
/// difference in the base unit, never 0; [note] is the reason.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false)
final class StockAdjustmentRequest {
  const new({required this.quantity, required this.note})
    : assert(quantity != 0, 'a stock adjustment of 0 is never sent');

  @JsonKey(includeToJson: true)
  String get type => 'adjustment';
  final int quantity;
  final String note;

  Map<String, Object?> toJson() => _$StockAdjustmentRequestToJson(this);
}
