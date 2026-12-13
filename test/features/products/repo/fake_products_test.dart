import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules the catalog filters and screens rely on. If the fake data
/// changes, these keep it useful.
void main() {
  test('60 products with unique ids, SKUs and barcodes', () {
    expect(fakeProducts, hasLength(60));
    Set<Object?> unique(Iterable<Object?> xs) => xs.toSet();
    expect(unique(fakeProducts.map((p) => p.id)), hasLength(60));
    expect(unique(fakeProducts.map((p) => p.sku)), hasLength(60));
    final barcodes = fakeProducts.map((p) => p.barcode).nonNulls.toList();
    expect(unique(barcodes), hasLength(barcodes.length));
  });

  test('counts per category follow the plan', () {
    int count(int category) =>
        fakeProducts.where((p) => p.categoryId == CategoryId(category)).length;
    expect([for (var c = 1; c <= 8; c++) count(c)], [10, 8, 7, 6, 7, 8, 6, 8]);
    final known = fakeCategories.map((c) => c.id).toSet();
    expect(fakeProducts.every((p) => known.contains(p.categoryId)), isTrue);
  });

  test('every brand is used; some brands span categories', () {
    expect(fakeBrands, hasLength(10));
    for (final brand in fakeBrands) {
      final categories = fakeProducts
          .where((p) => p.brandId == brand.id)
          .map((p) => p.categoryId)
          .toSet();
      expect(categories, isNotEmpty, reason: brand.name);
    }
    final spanning = fakeBrands.where(
      (b) =>
          fakeProducts
              .where((p) => p.brandId == b.id)
              .map((p) => p.categoryId)
              .toSet()
              .length >
          1,
    );
    expect(spanning.length, greaterThanOrEqualTo(4));
  });

  test('every barcode is a valid GTIN, every other product a label', () {
    for (final p in fakeProducts) {
      final barcode = p.barcode;
      if (barcode == null) {
        expect(ProductCode.parse(p.internalCode!), isA<InternalProductCode>());
      } else {
        expect(
          ProductCode.parse(barcode),
          isA<EanProductCode>(),
          reason: barcode,
        );
      }
    }
  });

  test('enough products without barcode, low and out of stock', () {
    expect(fakeProducts.where((p) => p.barcode == null), hasLength(12));
    expect(
      fakeProducts.where((p) => p.stockStatus == StockStatus.low),
      hasLength(8),
    );
    expect(
      fakeProducts.where((p) => p.stockStatus == StockStatus.out),
      hasLength(5),
    );
  });

  test('wholesale < student <= retail, all set, within range', () {
    for (final p in fakeProducts) {
      final w = p.prices.wholesale!;
      expect(w < p.prices.student, isTrue, reason: p.sku);
      expect(p.prices.student <= p.prices.retail, isTrue, reason: p.sku);
      expect(p.prices.retail.minorUnits, inInclusiveRange(50, 45000));
    }
  });
}
