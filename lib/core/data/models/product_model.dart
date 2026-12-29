import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/data/models/category_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/product_image_model.dart';
import 'package:dental_warehouse/core/data/models/product_prices_model.dart';
import 'package:dental_warehouse/core/data/models/product_unit_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

export 'package:dental_warehouse/core/data/models/category_model.dart';
export 'package:dental_warehouse/core/data/models/product_prices_model.dart';
export 'package:dental_warehouse/core/data/models/product_unit_model.dart';

part 'product_model.g.dart';

/// One price to show: its tier and the server's amounts; null when the
/// product has no price at that tier.
typedef TierPrice = ({PriceTier tier, MoneyPair? price});

/// The `product` object of the API, as sent (docs/api_contract.md).
/// Shared by the catalog, the sale and the scanner.
///
/// Unknown keys are ignored, so `prices.cost` and `cost_missing` (super
/// admins) are never read.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class ProductModel {
  const new({
    required this.id,
    required this.name,
    required this.productCode,
    required this.category,
    required this.prices,
    required this.stockQuantity,
    this.manufacturer,
    this.barcode,
    this.description,
    this.imageUrl,
    this.images = const [],
    this.categoryKey,
    this.priceCurrency,
    this.missingPrices = const {},
    this.firstMaxDiscountPercent,
    this.secondMaxDiscountPercent,
    this.minPrices = const MinPricesModel(),
    this.minStockAlert = 0,
    this.isLowStock = false,
    this.isActive = true,
    this.createdAt,
    this.units = const [],
    this.stockBreakdown = const [],
    this.firstPriceLabel,
    this.secondPriceLabel,
    this.matchedUnit,
    this.recognitionTexts = const [],
    this.warnings = const [],
  });

  factory fromJson(Map<String, Object?> json) => _$ProductModelFromJson(json);

  final int id;
  final String name;
  final String productCode;
  final String? manufacturer;
  final String? barcode;
  final String? description;
  final String? imageUrl;

  /// Every photo, up to 6. Empty when the product has none.
  final List<ProductImageModel> images;
  final CategoryModel category;

  /// The key of the main category; null when that category has no key.
  final String? categoryKey;

  /// The currency the prices were entered in; the server converts the
  /// other side.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final Currency? priceCurrency;
  final ProductPricesModel prices;

  /// The tiers with no price yet. The server sends them as 0 in [prices]
  /// and refuses to sell them (`price_missing`).
  @JsonKey(fromJson: missingPricesFromJson, toJson: missingPricesToJson)
  final Set<PriceTier> missingPrices;

  /// The largest discount allowed at each price, 0 to 100; null is no
  /// limit. The server's [minPrices] are the resulting lowest prices.
  final num? firstMaxDiscountPercent;
  final num? secondMaxDiscountPercent;
  final MinPricesModel minPrices;
  final int stockQuantity;
  final int minStockAlert;
  final bool isLowStock;

  /// Inactive products are hidden from the catalog and the sale.
  final bool isActive;
  final DateTime? createdAt;

  /// The packaging units, the base one included (v15). Empty: the product
  /// has a single unit. [stockQuantity] is always in the base unit.
  final List<ProductUnitModel> units;

  /// [stockQuantity] split into [units] by the server, biggest first.
  final List<StockPartModel> stockBreakdown;

  /// What the server calls the two prices of this product (v15).
  final String? firstPriceLabel;
  final String? secondPriceLabel;

  /// The unit whose barcode was read (`GET /products/barcode/{code}`). Never
  /// cached: it belongs to one scan.
  @JsonKey(includeToJson: false)
  final ProductUnitModel? matchedUnit;

  /// What is printed on the box, up to `RecognitionTexts.max`: only for
  /// recognizing the product from a photo and for search. Never shown in
  /// place of [name].
  final List<String> recognitionTexts;

  /// What the server says about a change it just saved (for example a text
  /// another product has too). Never cached: it belongs to one answer.
  @JsonKey(includeToJson: false, fromJson: warningsFromJson)
  final List<String> warnings;

  Map<String, Object?> toJson() => _$ProductModelToJson(this);

  /// Checks the values the app relies on. Throws
  /// [InvalidDataException] (an unknown `ApiError` through
  /// `ErrorHandler.guard`) for a bad id, a blank name or product code, or
  /// a negative stock alert.
  void validate() {
    if (id <= 0) throw InvalidDataException('product id $id must be > 0');
    if (name.trim().isEmpty || productCode.trim().isEmpty) {
      throw InvalidDataException('product $id needs a name and product_code');
    }
    if (minStockAlert < 0) {
      throw InvalidDataException('product $id has a negative min_stock_alert');
    }
  }

  num? maxDiscountPercent(PriceTier tier) => switch (tier) {
    PriceTier.first => firstMaxDiscountPercent,
    PriceTier.second => secondMaxDiscountPercent,
  };

  /// Out at 0 or below; low when the server says so; otherwise in stock.
  StockStatus get stockStatus => stockQuantity <= 0
      ? StockStatus.out
      : isLowStock
      ? StockStatus.low
      : StockStatus.inStock;

  /// [images] as shown: the main one first, then by `sort_order` (the
  /// dashboard can make a photo the main one without moving it).
  List<ProductImageModel> get orderedImages => [...images]
    ..sort(
      (a, b) => a.isPrimary != b.isPrimary
          ? (a.isPrimary ? -1 : 1)
          : a.sortOrder.compareTo(b.sortOrder),
    );

  ProductUnitModel? get baseUnit => units.where((u) => u.isBase).firstOrNull;

  /// More than one unit: the seller chooses which one to sell.
  bool get hasUnitChoice => units.length > 1;

  /// The unit with this `units[].id`.
  ProductUnitModel? unit(int? id) => units.where((u) => u.id == id).firstOrNull;

  /// How many of [unit] the stock still holds.
  int stockIn(ProductUnitModel unit) =>
      stockQuantity <= 0 ? 0 : stockQuantity ~/ unit.factor;

  /// This product as read by the barcode of its unit [id].
  ProductModel matching(int? id) {
    final found = unit(id);
    return found == null
        ? this
        : ProductModel.fromJson({...toJson(), 'matched_unit': found.toJson()});
  }

  /// The units with a barcode of their own.
  List<ProductUnitModel> get extraUnits => [
    for (final unit in units)
      if (!unit.isBase) unit,
  ];

  /// The photos to show, in order: [images], else the one at [imageUrl].
  List<String> get photoUrls {
    final urls = [
      for (final image in orderedImages)
        if (image.url.trim().isNotEmpty) image.url,
    ];
    if (urls.isNotEmpty) return urls;
    final single = imageUrl?.trim() ?? '';
    return [if (single.isNotEmpty) single];
  }

  /// The names of this product's two prices: the server's, else
  /// `KPriceLabels`.
  PriceNames get priceLabels => priceLabelsFor(
    key: categoryKey ?? category.key,
    parentKey: category.parent?.key,
    table: KPriceLabels.byMainKey,
    own: (
      first: firstPriceLabel ?? category.firstPriceLabel,
      second: secondPriceLabel ?? category.secondPriceLabel,
    ),
    parent: category.parent?.serverPriceLabels,
  );

  /// The prices shown for this product, in display order: first, second.
  List<TierPrice> get shownPrices => [
    for (final tier in PriceTier.values)
      (
        tier: tier,
        price: missingPrices.contains(tier) ? null : prices.of(tier),
      ),
  ];

  /// The price a new line starts on: the first, or the second when only the
  /// first is missing (ADR-0008, D1). Null when the product has no price at
  /// all and cannot be sold.
  PriceTier? get startTier =>
      PriceTier.values.where((t) => !missingPrices.contains(t)).firstOrNull;

  /// The list price for [tier] (display only; the server prices the sale).
  MoneyPair priceFor(PriceTier tier) => prices.of(tier);

  @override
  bool operator ==(Object other) =>
      other is ProductModel &&
      other.id == id &&
      other.name == name &&
      other.productCode == productCode &&
      other.manufacturer == manufacturer &&
      other.barcode == barcode &&
      other.description == description &&
      other.imageUrl == imageUrl &&
      _sameList(other.images, images) &&
      other.category == category &&
      other.categoryKey == categoryKey &&
      other.priceCurrency == priceCurrency &&
      other.prices == prices &&
      other.missingPrices.length == missingPrices.length &&
      other.missingPrices.containsAll(missingPrices) &&
      other.firstMaxDiscountPercent == firstMaxDiscountPercent &&
      other.secondMaxDiscountPercent == secondMaxDiscountPercent &&
      other.minPrices == minPrices &&
      other.stockQuantity == stockQuantity &&
      other.minStockAlert == minStockAlert &&
      other.isLowStock == isLowStock &&
      other.isActive == isActive &&
      other.createdAt == createdAt &&
      _sameList(other.units, units) &&
      _sameList(other.stockBreakdown, stockBreakdown) &&
      other.firstPriceLabel == firstPriceLabel &&
      other.secondPriceLabel == secondPriceLabel &&
      other.matchedUnit == matchedUnit &&
      _sameList(other.recognitionTexts, recognitionTexts) &&
      _sameList(other.warnings, warnings);

  static bool _sameList<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    productCode,
    manufacturer,
    barcode,
    description,
    imageUrl,
    Object.hashAll(images),
    category,
    categoryKey,
    priceCurrency,
    prices,
    Object.hashAllUnordered(missingPrices),
    firstMaxDiscountPercent,
    secondMaxDiscountPercent,
    minPrices,
    stockQuantity,
    minStockAlert,
    isLowStock,
    isActive,
    createdAt,
    Object.hashAll(units),
    Object.hashAll(stockBreakdown),
    firstPriceLabel,
    secondPriceLabel,
    matchedUnit,
    Object.hashAll(recognitionTexts),
    Object.hashAll(warnings),
  ]);

  @override
  String toString() => 'ProductModel($id, $productCode, $name)';
}

/// `warnings[]` as Arabic texts: plain texts, or objects with a `message`.
/// Anything else is left out, never an error: the change is already saved.
List<String> warningsFromJson(Object? json) => [
  if (json is List)
    for (final row in json)
      if (switch (row) {
            final String text => text,
            {'message': final String text} => text,
            _ => '',
          }.trim()
          case final text when text.isNotEmpty)
        text,
];
