import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:meta/meta.dart';

/// One type-ahead result (`GET /products/search`).
///
/// A search result has one price and no category, so when the device
/// already has the full product (cached catalog) it is used instead:
/// [KnownProductHit] shows both prices with the category's price names;
/// [SearchOnlyHit] shows the one price the server sent, under the name the
/// server gives it.
@immutable
sealed class ProductHit {
  const new();

  int get id;
  String get name;
  String get productCode;
  int get stockQuantity;
  String? get imageUrl;

  /// The units to choose from; empty: a single unit.
  List<ProductUnitModel> get units;
  List<StockPartModel> get stockBreakdown;
  PriceNames get priceLabels;

  /// The price a new line starts on; null when the product cannot be sold.
  PriceTier? get startTier;
}

final class KnownProductHit extends ProductHit {
  const new(this.product);

  final ProductModel product;

  @override
  int get id => product.id;
  @override
  String get name => product.name;
  @override
  String get productCode => product.productCode;
  @override
  int get stockQuantity => product.stockQuantity;
  @override
  String? get imageUrl => product.imageUrl;
  @override
  List<ProductUnitModel> get units => product.units;
  @override
  List<StockPartModel> get stockBreakdown => product.stockBreakdown;
  @override
  PriceNames get priceLabels => product.priceLabels;
  @override
  PriceTier? get startTier => product.startTier;

  @override
  bool operator ==(Object other) =>
      other is KnownProductHit && other.product == product;

  @override
  int get hashCode => product.hashCode;
}

final class SearchOnlyHit extends ProductHit {
  const new(this.item);

  final ProductSearchItemModel item;

  @override
  int get id => item.id;
  @override
  String get name => item.name;
  @override
  String get productCode => item.productCode;
  @override
  int get stockQuantity => item.stockQuantity;
  @override
  String? get imageUrl => item.imageUrl;
  @override
  List<ProductUnitModel> get units => item.units;
  @override
  List<StockPartModel> get stockBreakdown => item.stockBreakdown;
  @override
  PriceNames get priceLabels => item.priceLabels;

  /// The server sent one price. When it is missing the other one is tried:
  /// the server refuses it when that is missing too.
  @override
  PriceTier get startTier => !item.priceMissing
      ? item.price.tier
      : PriceTier.values.firstWhere((t) => t != item.price.tier);

  @override
  bool operator ==(Object other) =>
      other is SearchOnlyHit && other.item == item;

  @override
  int get hashCode => item.hashCode;
}

/// The hits for one search, in the server's order. [cachedAt] is set
/// when the network was down and the cached catalog answered.
@immutable
final class ProductHitsModel {
  const new(this.hits, {this.cachedAt});

  final List<ProductHit> hits;
  final DateTime? cachedAt;
}
