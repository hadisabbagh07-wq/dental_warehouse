import 'package:dental_warehouse/core/constants/design/k_price_groups.dart';
import 'package:dental_warehouse/core/data/models/category_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/product_prices_model.dart';
import 'package:dental_warehouse/core/logic/business/customers/customer_role.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

export 'package:dental_warehouse/core/data/models/category_model.dart';
export 'package:dental_warehouse/core/data/models/product_prices_model.dart';

part 'product_model.g.dart';

/// One price to show: its tier and the server's amounts.
typedef TierPrice = ({PricingTier tier, MoneyPair price});

/// The `product` object of the API, as sent (docs/api_contract.md).
/// Shared by the catalog, the sale and the scanner.
///
/// Unknown keys are ignored, so `prices.cost` (admins) and `price`
/// (`price_tier` lists) are never read.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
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
    this.minStockAlert = 0,
    this.isLowStock = false,
    this.isActive = true,
    this.createdAt,
  });

  factory fromJson(Map<String, Object?> json) => _$ProductModelFromJson(json);

  final int id;
  final String name;
  final String productCode;
  final String? manufacturer;
  final String? barcode;
  final String? description;
  final String? imageUrl;
  final CategoryModel category;
  final ProductPricesModel prices;
  final int stockQuantity;
  final int minStockAlert;
  final bool isLowStock;

  /// Inactive products are hidden from the catalog and the sale.
  final bool isActive;
  final DateTime? createdAt;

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

  /// Out at 0 or below; low when the server says so; otherwise in stock.
  StockStatus get stockStatus => stockQuantity <= 0
      ? StockStatus.out
      : isLowStock
      ? StockStatus.low
      : StockStatus.inStock;

  /// `category.price_group` when sent, else `KPriceGroups`, else unknown.
  PriceGroup? get priceGroup => resolvePriceGroup(
    sent: category.sentPriceGroup,
    mainCategoryId: category.mainCategoryId,
    byMainCategory: KPriceGroups.byMainCategory,
  );

  /// The prices shown for this product, in display order.
  List<TierPrice> get shownPrices => [
    for (final tier in tiersShownFor(priceGroup))
      (tier: tier, price: prices.of(tier)),
  ];

  /// What a customer of [role] pays (display only; the server prices the
  /// sale).
  TierPrice priceFor(CustomerRole role) {
    final tier = tierForCustomer(priceGroup, role);
    return (tier: tier, price: prices.of(tier));
  }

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
      other.category == category &&
      other.prices == prices &&
      other.stockQuantity == stockQuantity &&
      other.minStockAlert == minStockAlert &&
      other.isLowStock == isLowStock &&
      other.isActive == isActive &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    productCode,
    manufacturer,
    barcode,
    description,
    imageUrl,
    category,
    prices,
    stockQuantity,
    minStockAlert,
    isLowStock,
    isActive,
    createdAt,
  );

  @override
  String toString() => 'ProductModel($id, $productCode, $name)';
}
