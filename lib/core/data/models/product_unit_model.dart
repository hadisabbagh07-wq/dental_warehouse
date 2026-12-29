import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/product_prices_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'product_unit_model.g.dart';

/// One packaging unit of a product (`units[]`, v15): the piece, the box of
/// 10... The base unit (factor 1) shares the product's own prices and
/// barcode. Its cost is not a field here, so it is never read or cached.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class ProductUnitModel {
  const new({
    required this.id,
    required this.unitId,
    required this.name,
    required this.factor,
    required this.prices,
    this.isBase = false,
    this.barcode,
    this.minPrices = const MinPricesModel(),
    this.missingPrices = const {},
    this.firstMaxDiscountPercent,
    this.secondMaxDiscountPercent,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ProductUnitModelFromJson(json);

  /// This unit of this product: the `product_unit_id` of a sale line.
  final int id;

  /// The unit of measure (`GET /units`), once per product.
  final int unitId;
  final String name;

  /// How many base units it holds.
  final int factor;
  final bool isBase;
  final String? barcode;

  /// The prices of one of this unit, not of its pieces.
  final ProductPricesModel prices;
  final MinPricesModel minPrices;

  /// The tiers this unit has no price at yet; it cannot be sold at them.
  @JsonKey(fromJson: missingPricesFromJson, toJson: missingPricesToJson)
  final Set<PriceTier> missingPrices;
  final num? firstMaxDiscountPercent;
  final num? secondMaxDiscountPercent;

  num? maxDiscountPercent(PriceTier tier) => switch (tier) {
    PriceTier.first => firstMaxDiscountPercent,
    PriceTier.second => secondMaxDiscountPercent,
  };

  /// The price of one unit at [tier]; null when it has none.
  MoneyPair? priceOf(PriceTier tier) =>
      missingPrices.contains(tier) ? null : prices.of(tier);

  /// The price a new line of this unit starts on; null when it has none.
  PriceTier? get startTier =>
      PriceTier.values.where((t) => !missingPrices.contains(t)).firstOrNull;

  Map<String, Object?> toJson() => _$ProductUnitModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is ProductUnitModel &&
      other.id == id &&
      other.unitId == unitId &&
      other.name == name &&
      other.factor == factor &&
      other.isBase == isBase &&
      other.barcode == barcode &&
      other.prices == prices &&
      other.minPrices == minPrices &&
      other.missingPrices.length == missingPrices.length &&
      other.missingPrices.containsAll(missingPrices) &&
      other.firstMaxDiscountPercent == firstMaxDiscountPercent &&
      other.secondMaxDiscountPercent == secondMaxDiscountPercent;

  @override
  int get hashCode => Object.hash(
    id,
    unitId,
    name,
    factor,
    isBase,
    barcode,
    prices,
    minPrices,
    Object.hashAllUnordered(missingPrices),
    firstMaxDiscountPercent,
    secondMaxDiscountPercent,
  );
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
