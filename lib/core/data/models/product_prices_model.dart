import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'product_prices_model.g.dart';

/// A product's two prices, each a [MoneyPair] from the server.
///
/// **No cost field.** Laravel sends `prices.cost` to super admins; it is
/// not a field here, so it is never read, shown or cached, for any role
/// (CLAUDE.md section 1).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class ProductPricesModel {
  const new({required this.first, required this.second});

  factory fromJson(Map<String, Object?> json) =>
      _$ProductPricesModelFromJson(json);

  final MoneyPair first;
  final MoneyPair second;

  MoneyPair of(PriceTier tier) => switch (tier) {
    PriceTier.first => first,
    PriceTier.second => second,
  };

  Map<String, Object?> toJson() => _$ProductPricesModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is ProductPricesModel &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(first, second);
}

/// `min_prices`: the lowest price the seller may give at each tier, worked
/// out by the server from the product's max discount. Null when the tier
/// has no limit.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class MinPricesModel {
  const new({this.first, this.second});

  factory fromJson(Map<String, Object?> json) => _$MinPricesModelFromJson(json);

  final MoneyPair? first;
  final MoneyPair? second;

  MoneyPair? of(PriceTier tier) => switch (tier) {
    PriceTier.first => first,
    PriceTier.second => second,
  };

  Map<String, Object?> toJson() => _$MinPricesModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is MinPricesModel && other.first == first && other.second == second;

  @override
  int get hashCode => Object.hash(first, second);
}

/// Reads `missing_prices`; a tier this app does not know is left out.
Set<PriceTier> missingPricesFromJson(List<Object?>? json) => {
  for (final tier in PriceTier.values)
    if (json?.contains(tier.name) ?? false) tier,
};

List<String> missingPricesToJson(Set<PriceTier> tiers) => [
  for (final tier in tiers) tier.name,
];
