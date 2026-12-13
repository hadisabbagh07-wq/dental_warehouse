import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_response_model.freezed.dart';
part 'product_response_model.g.dart';

/// The `product` object of the API, as sent (docs/api_contract.md).
/// `wholesale_usd_cents` is left out for users without
/// `view_wholesale_price`.
@freezed
abstract class ProductResponseModel with _$ProductResponseModel {
  const factory({
    required int id,
    required String name,
    required String sku,
    @JsonKey(name: 'category_id') required int categoryId,
    required String unit,
    @JsonKey(name: 'stock_quantity') required int stockQuantity,
    @JsonKey(name: 'retail_usd_cents') required int retailUsdCents,
    @JsonKey(name: 'student_usd_cents') required int studentUsdCents,
    String? barcode,
    @JsonKey(name: 'internal_code') String? internalCode,
    @JsonKey(name: 'brand_id') int? brandId,
    @JsonKey(name: 'low_stock_threshold') @Default(0) int lowStockThreshold,

    /// Left out of the JSON (not null) when absent, like the server does.
    @JsonKey(name: 'wholesale_usd_cents', includeIfNull: false)
    int? wholesaleUsdCents,
  }) = _ProductResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$ProductResponseModelFromJson(json);

  factory fromProduct(ProductModel p) => ProductResponseModel(
    id: p.id.value,
    name: p.name,
    sku: p.sku,
    barcode: p.barcode,
    internalCode: p.internalCode,
    categoryId: p.categoryId.value,
    brandId: p.brandId?.value,
    unit: p.unit,
    stockQuantity: p.stockQuantity,
    lowStockThreshold: p.lowStockThreshold,
    retailUsdCents: p.prices.retail.minorUnits,
    studentUsdCents: p.prices.student.minorUnits,
    wholesaleUsdCents: p.prices.wholesale?.minorUnits,
  );

  /// Validates at the boundary. Throws [InvalidDataException] for values
  /// the app cannot trust (`ErrorHandler.guard` turns it into an
  /// `ApiError`): a bad id, a blank name or SKU, a negative price, an
  /// `internal_code` that is not `DW-` and 6 digits.
  ProductModel toProduct() {
    if (id <= 0) throw const InvalidDataException('product id must be > 0');
    if (name.trim().isEmpty || sku.trim().isEmpty) {
      throw const InvalidDataException('product name and sku required');
    }
    if (lowStockThreshold < 0) {
      throw const InvalidDataException('low_stock_threshold must be >= 0');
    }
    final prices = ProductPrices.validate(
      retail: Money.usdCents(retailUsdCents),
      student: Money.usdCents(studentUsdCents),
      wholesale: wholesaleUsdCents == null
          ? null
          : Money.usdCents(wholesaleUsdCents!),
    );
    if (prices == null) {
      throw InvalidDataException('product $id has a negative price');
    }
    final code = barcode?.trim();
    final internal = internalCode?.trim() ?? '';
    final label = internal.isEmpty ? null : ProductCode.parse(internal);
    if (label != null && label is! InternalProductCode) {
      throw InvalidDataException('product $id has a bad internal_code');
    }
    return ProductModel(
      id: ProductId(id),
      name: name.trim(),
      sku: sku.trim(),
      barcode: code == null || code.isEmpty ? null : code,
      internalCode: label?.value,
      categoryId: CategoryId(categoryId),
      brandId: brandId == null ? null : BrandId(brandId!),
      unit: unit,
      stockQuantity: stockQuantity,
      lowStockThreshold: lowStockThreshold,
      prices: prices,
    );
  }
}
