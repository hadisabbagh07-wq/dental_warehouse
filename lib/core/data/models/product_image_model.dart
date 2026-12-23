import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'product_image_model.g.dart';

/// One photo of a product (`images[]`, target contract).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class ProductImageModel {
  const new({required this.id, required this.url, this.sortOrder = 0});

  factory fromJson(Map<String, Object?> json) =>
      _$ProductImageModelFromJson(json);

  final int id;
  final String url;

  /// Lowest first.
  final int sortOrder;

  Map<String, Object?> toJson() => _$ProductImageModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is ProductImageModel &&
      other.id == id &&
      other.url == url &&
      other.sortOrder == sortOrder;

  @override
  int get hashCode => Object.hash(id, url, sortOrder);
}
