import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CatalogQueryModel', () {
    test('activeFilterCount counts filters, not text or page', () {
      expect(const CatalogQueryModel(text: 'x', page: 3).activeFilterCount, 0);
      const q = CatalogQueryModel(
        text: 'x',
        categories: {CategoryId(1), CategoryId(2)},
        brands: {BrandId(1)},
        stock: {StockStatus.low},
        barcode: BarcodeFilter.none,
      );
      expect(q.activeFilterCount, 5);
      expect(q.withoutFilters(), const CatalogQueryModel(text: 'x'));
    });
  });
}
