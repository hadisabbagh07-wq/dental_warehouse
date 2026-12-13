import 'package:dental_warehouse/core/logic/business/pricing/product_prices.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/features/products/data/models/brand_model.dart';
import 'package:dental_warehouse/features/products/data/models/category_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

export 'package:dental_warehouse/core/logic/business/pricing/product_prices.dart';
export 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
export 'package:dental_warehouse/features/products/data/models/brand_model.dart';
export 'package:dental_warehouse/features/products/data/models/category_model.dart';

part 'product_model.freezed.dart';

extension type const ProductId(int value);

/// A product as the app uses it. Built from `ProductResponseModel`, which
/// validates the wire data first.
@freezed
abstract class ProductModel with _$ProductModel {
  const factory({
    required ProductId id,

    /// Arabic name with the usual trade name.
    required String name,
    required String sku,
    required CategoryId categoryId,

    /// Selling unit, free text from the server ("علبة", "قطعة").
    required String unit,
    required int stockQuantity,

    /// At or below this quantity the product is "low". 0: never low.
    required int lowStockThreshold,

    /// USD base prices. No wholesale unless the user may see it.
    required ProductPrices prices,

    /// Manufacturer barcode; null for the ~150 products without one.
    String? barcode,

    /// The warehouse's printed label (`DW-000123`, docs/api_contract.md),
    /// for products without a manufacturer barcode; some others too.
    String? internalCode,
    BrandId? brandId,
  }) = _ProductModel;

  const new _();

  StockStatus get stockStatus =>
      stockStatusOf(quantity: stockQuantity, lowThreshold: lowStockThreshold);
}
