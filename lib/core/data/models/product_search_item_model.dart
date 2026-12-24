import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'product_search_item_model.g.dart';

/// One result of the type-ahead `GET /products/search` (docs/api_contract.md
/// "Search result"): a plain list, **one** price for the tier asked, and
/// only the key of the main category. Shared by the catalog, the sale and
/// purchases.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class ProductSearchItemModel {
  const new({
    required this.id,
    required this.name,
    required this.productCode,
    required this.price,
    required this.stockQuantity,
    this.manufacturer,
    this.barcode,
    this.imageUrl,
    this.categoryKey,
    this.priceCurrency,
    this.priceMissing = false,
    this.minPrice,
    this.isLowStock = false,
    this.isActive = true,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ProductSearchItemModelFromJson(json);

  final int id;
  final String name;
  final String productCode;
  final String? manufacturer;
  final String? barcode;
  final String? imageUrl;

  /// The key of the main category; null when that category has no key.
  final String? categoryKey;
  final SearchPriceModel price;

  /// The currency the prices were entered in.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final Currency? priceCurrency;

  /// The tier asked has no price yet: [price] is 0 and cannot be sold.
  final bool priceMissing;

  /// The lowest price the seller may give at the tier asked; null is no
  /// limit.
  final MoneyPair? minPrice;
  final int stockQuantity;
  final bool isLowStock;

  /// Inactive products are hidden from the catalog and the sale.
  final bool isActive;

  Map<String, Object?> toJson() => _$ProductSearchItemModelToJson(this);

  /// Throws [InvalidDataException] for a bad id or a blank name or code.
  void validate() {
    if (id <= 0) throw InvalidDataException('product id $id must be > 0');
    if (name.trim().isEmpty || productCode.trim().isEmpty) {
      throw InvalidDataException('product $id needs a name and product_code');
    }
  }

  /// Out at 0 or below; low when the server says so; otherwise in stock.
  StockStatus get stockStatus => stockQuantity <= 0
      ? StockStatus.out
      : isLowStock
      ? StockStatus.low
      : StockStatus.inStock;

  @override
  bool operator ==(Object other) =>
      other is ProductSearchItemModel &&
      other.id == id &&
      other.name == name &&
      other.productCode == productCode &&
      other.manufacturer == manufacturer &&
      other.barcode == barcode &&
      other.imageUrl == imageUrl &&
      other.categoryKey == categoryKey &&
      other.price == price &&
      other.priceCurrency == priceCurrency &&
      other.priceMissing == priceMissing &&
      other.minPrice == minPrice &&
      other.stockQuantity == stockQuantity &&
      other.isLowStock == isLowStock &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    productCode,
    manufacturer,
    barcode,
    imageUrl,
    categoryKey,
    price,
    priceCurrency,
    priceMissing,
    minPrice,
    stockQuantity,
    isLowStock,
    isActive,
  );

  @override
  String toString() => 'ProductSearchItemModel($id, $productCode, $name)';
}

/// `price` of a search result: `{tier, tier_label, usd, syp}`, flat.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class SearchPriceModel {
  const new({
    required this.tier,
    required this.usd,
    required this.syp,
    this.tierLabel,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$SearchPriceModelFromJson(json);

  final PriceTier tier;
  final String? tierLabel;

  @UsdValueConverter()
  final MoneyValue usd;

  @SypValueConverter()
  final MoneyValue syp;

  /// The amount as a [MoneyPair], exactly as sent.
  MoneyPair get pair => MoneyPair(usd: usd, syp: syp);

  Map<String, Object?> toJson() => _$SearchPriceModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is SearchPriceModel &&
      other.tier == tier &&
      other.tierLabel == tierLabel &&
      other.usd == usd &&
      other.syp == syp;

  @override
  int get hashCode => Object.hash(tier, tierLabel, usd, syp);
}
