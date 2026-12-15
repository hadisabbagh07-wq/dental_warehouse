import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'products_query_request.g.dart';

/// The query of `GET /products` (docs/api_contract.md). Null values are
/// left out; `low_stock` is sent as `1` only when set.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, includeIfNull: false)
final class ProductsQueryRequest {
  const new({
    this.search,
    this.categoryId,
    this.manufacturer,
    this.lowStock = false,
    this.page = 1,
    this.perPage,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ProductsQueryRequestFromJson(json);

  /// Matches name, product_code, barcode and manufacturer.
  final String? search;

  /// A main category includes its subcategories.
  final int? categoryId;
  final String? manufacturer;

  @JsonKey(toJson: _flag, fromJson: _readFlag)
  final bool lowStock;
  final int page;
  final int? perPage;

  Map<String, Object?> toJson() => _$ProductsQueryRequestToJson(this);

  static int? _flag(bool value) => value ? 1 : null;
  static bool _readFlag(Object? value) => value == 1 || value == '1';

  @override
  bool operator ==(Object other) =>
      other is ProductsQueryRequest &&
      other.search == search &&
      other.categoryId == categoryId &&
      other.manufacturer == manufacturer &&
      other.lowStock == lowStock &&
      other.page == page &&
      other.perPage == perPage;

  @override
  int get hashCode =>
      Object.hash(search, categoryId, manufacturer, lowStock, page, perPage);
}
