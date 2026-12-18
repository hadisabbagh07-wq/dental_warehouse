import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

Map<String, Object?> _product() => Map.of(
  apiData('04_products_stock/show_product__success_200')!
      as Map<String, Object?>,
);

void main() {
  test('every product in the collection examples parses', () {
    var count = 0;
    for (final f in allApiFixtures()) {
      final data = f.response['data'];
      final rows = switch (data) {
        {'items': final List<Object?> items} => items,
        {'product_code': _} => [data],
        _ => const <Object?>[],
      };
      for (final row in rows.cast<Map<String, Object?>>()) {
        if (!row.containsKey('category')) continue;
        ProductModel.fromJson(row).validate();
        count++;
      }
    }
    expect(count, greaterThan(10));
  });

  test('reads every field; cost (super admin example) is never read', () {
    expect(_product()['prices'], contains('cost'));
    final p = ProductModel.fromJson(_product());
    expect(p.id, 4);
    expect(p.productCode, 'MED-004');
    expect(p.manufacturer, 'Asia Pharma');
    expect(p.barcode, '6291000000134');
    expect(p.imageUrl, endsWith('med-004.jpg'));
    expect(p.category.id, 1);
    expect(p.category.key, 'human');
    expect(p.category.parent, isNull);
    expect(p.category.mainCategoryId, 1);
    expect(p.stockQuantity, 190);
    expect(p.minStockAlert, 30);
    expect(p.isLowStock, isFalse);
    expect(p.isActive, isTrue);
    expect(p.createdAt, DateTime.utc(2026, 12, 17, 21, 57, 3));
    expect(p.prices.first.syp.toDecimalString(), '230');
    expect(p.prices.second.syp.toDecimalString(), '190');
    expect(const MoneyFormatter().formatValue(p.prices.first.usd), r'$1.75');
    expect(p.prices.of(PriceTier.second), p.prices.second);
    expect(p.toJson().toString(), isNot(contains('cost')));
  });

  test('the worker example (no cost) reads the same prices', () {
    final worker = ProductModel.fromJson(
      apiData('04_products_stock/show_product__worker_no_cost_price_200')!
          as Map<String, Object?>,
    );
    expect(worker, ProductModel.fromJson(_product()));
  });

  test('to JSON and back is the same product', () {
    final p = ProductModel.fromJson(_product());
    expect(ProductModel.fromJson(p.toJson()), p);
    expect(ProductModel.fromJson(p.toJson()).hashCode, p.hashCode);
  });

  test('nullable fields may be null; defaults apply', () {
    final p = ProductModel.fromJson(
      {
        ..._product(),
        'manufacturer': null,
        'barcode': null,
        'description': null,
        'image_url': null,
        'category': {'id': 7, 'key': null, 'name': 'x', 'parent': null},
      }..remove('min_stock_alert'),
    );
    expect(p.manufacturer, isNull);
    expect(p.barcode, isNull);
    expect(p.minStockAlert, 0);
    expect(p.category.mainCategoryId, 7);
  });

  test('validate rejects data the app cannot trust', () {
    for (final patch in [
      {'id': 0},
      {'name': ' '},
      {'product_code': ''},
      {'min_stock_alert': -1},
    ]) {
      expect(
        () => ProductModel.fromJson({..._product(), ...patch}).validate(),
        throwsA(isA<InvalidDataException>()),
        reason: '$patch',
      );
    }
  });

  test('stock status: out at 0, low when the server says so', () {
    ProductModel with_(int qty, {bool low = false}) => ProductModel.fromJson({
      ..._product(),
      'stock_quantity': qty,
      'is_low_stock': low,
    });
    expect(with_(0, low: true).stockStatus, StockStatus.out);
    expect(with_(-2).stockStatus, StockStatus.out);
    expect(with_(5, low: true).stockStatus, StockStatus.low);
    expect(with_(50).stockStatus, StockStatus.inStock);
  });

  group('price labels', () {
    ProductModel inCategory(Map<String, Object?> category) =>
        ProductModel.fromJson({..._product(), 'category': category});

    test('a main category key names the prices', () {
      final p = ProductModel.fromJson(_product());
      expect(p.category.mainKey, 'human');
      expect(p.priceLabels, PriceLabelSet.doctorPublic);
      expect(p.shownPrices.map((s) => s.tier), PriceTier.values);
      expect(p.shownPrices.first.price, p.prices.first);
      expect(p.priceFor(PriceTier.second), p.prices.second);
    });

    test('a subcategory product takes the key of its parent', () {
      final created = ProductModel.fromJson(
        apiData('04_products_stock/create_product_usd__success_201')!
            as Map<String, Object?>,
      );
      expect(created.category.key, isNull);
      expect(created.category.parent?.key, isNull);
      expect(created.priceLabels, PriceLabelSet.fallback);

      final labs = inCategory({
        'id': 30,
        'key': null,
        'name': 'x',
        'parent': {'id': 2, 'key': 'labs', 'name': 'مخابر'},
      });
      expect(labs.category.mainKey, 'labs');
      expect(labs.category.mainCategoryId, 2);
      expect(labs.priceLabels, PriceLabelSet.wholesaleRetail);
    });

    test('an unknown key gives the generic names', () {
      final p = inCategory({'id': 3, 'key': 'vet', 'name': 'x'});
      expect(p.priceLabels, PriceLabelSet.fallback);
    });
  });

  test('the category tree example: six main categories with fixed keys', () {
    final tree = [
      for (final row
          in apiData('03_categories/categories_tree__success_200')!
              as List<Object?>)
        CategoryTreeModel.fromJson(row! as Map<String, Object?>),
    ];
    expect(tree.map((c) => c.key), [
      'human',
      'labs',
      'dental',
      'pharmacists',
      'braces',
      'medical_devices',
    ]);
    expect(tree.every((c) => c.type == CategoryType.category), isTrue);
    expect(tree.first.parentId, isNull);
    expect(CategoryTreeModel.fromJson(tree.first.toJson()), tree.first);
  });

  test('a subcategory in the tree has key null and its parent id', () {
    final main = CategoryTreeModel.fromJson(const {
      'id': 7,
      'key': null,
      'name': 'مستحضرات أطفال',
      'type': 'category',
      'parent_id': null,
      'subcategories': [
        {
          'id': 8,
          'key': null,
          'name': 'حليب أطفال وأغذية',
          'type': 'subcategory',
          'parent_id': 7,
        },
      ],
    });
    final sub = main.subcategories.single;
    expect(sub.type, CategoryType.subcategory);
    expect(sub.key, isNull);
    expect(sub.parentId, 7);
    expect(sub.subcategories, isEmpty);
  });
}
