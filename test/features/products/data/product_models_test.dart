import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_response_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_list_response_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_response_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _json({Map<String, Object?> extra = const {}}) => {
  'id': 7,
  'name': ' بوند تيترك N-Bond ',
  'sku': 'CMP-107',
  'barcode': '6291000000007',
  'category_id': 1,
  'brand_id': 4,
  'unit': 'عبوة',
  'stock_quantity': 9,
  'low_stock_threshold': 4,
  'retail_usd_cents': 6900,
  'student_usd_cents': 6300,
  ...extra,
};

void main() {
  group('ProductResponseModel', () {
    test('a response without wholesale parses (Worker)', () {
      final p = ProductResponseModel.fromJson(_json()).toProduct();
      expect(p.prices.wholesale, isNull);
      expect(p.prices.retail, const Money.usdCents(6900));
      expect(p.name, 'بوند تيترك N-Bond');
      expect(p.stockStatus, StockStatus.inStock);
    });

    test('wholesale is read when sent, and left out of JSON when absent', () {
      final admin = ProductResponseModel.fromJson(
        _json(extra: {'wholesale_usd_cents': 5200}),
      );
      expect(admin.toProduct().prices.wholesale, const Money.usdCents(5200));
      final worker = ProductResponseModel.fromJson(_json());
      expect(worker.toJson().containsKey('wholesale_usd_cents'), isFalse);
    });

    test('a blank barcode means none; no brand is allowed', () {
      final p = ProductResponseModel.fromJson(
        _json(extra: {'barcode': '  ', 'brand_id': null}),
      ).toProduct();
      expect(p.barcode, isNull);
      expect(p.brandId, isNull);
    });

    test('rejects negative prices, bad ids and blank names', () {
      for (final extra in [
        {'retail_usd_cents': -1},
        {'student_usd_cents': -1},
        {'wholesale_usd_cents': -1},
        {'id': 0},
        {'name': ' '},
        {'low_stock_threshold': -3},
      ]) {
        expect(
          () => ProductResponseModel.fromJson(_json(extra: extra)).toProduct(),
          throwsA(isA<InvalidDataException>()),
          reason: '$extra',
        );
      }
    });

    test('round-trips through fromProduct', () {
      final p = ProductResponseModel.fromJson(
        _json(extra: {'wholesale_usd_cents': 5200}),
      ).toProduct();
      expect(ProductResponseModel.fromProduct(p).toProduct(), p);
    });
  });

  group('CatalogFiltersResponseModel', () {
    test('skips bad categories and brands instead of failing', () {
      final filters = CatalogFiltersResponseModel.fromJson({
        'categories': [
          {'id': 1, 'name': 'تقويم', 'tint': 3},
          {'id': 0, 'name': 'bad id'},
          {'id': 2, 'name': '  '},
          {'id': 3, 'name': 'مواد طبع', 'tint': -2},
        ],
        'brands': [
          {'id': 1, 'name': 'GC'},
          {'id': -1, 'name': 'bad'},
        ],
      }).toFilters();
      expect(filters.categories.map((c) => c.id.value), [1, 3]);
      expect(filters.categories.last.tintIndex, 0);
      expect(filters.brands.single.name, 'GC');
    });
  });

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

  group('ProductListResponseModel', () {
    Map<String, Object?> page(Map<String, Object?> meta) => {
      'data': <Object?>[],
      'meta': {'current_page': 1, 'last_page': 1, ...meta},
    };

    test('meta.total is read when sent, null when omitted', () {
      expect(
        ProductListResponseModel.fromJson(page({'total': 24})).toPage().total,
        24,
      );
      expect(
        ProductListResponseModel.fromJson(page({})).toPage().total,
        isNull,
      );
    });

    test('a negative total is invalid data', () {
      expect(
        () => ProductListResponseModel.fromJson(page({'total': -1})).toPage(),
        throwsA(isA<InvalidDataException>()),
      );
    });
  });
}
