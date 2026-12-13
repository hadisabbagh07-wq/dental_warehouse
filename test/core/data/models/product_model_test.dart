import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/customers/customer_role.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';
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

  test('reads every field; cost is never read', () {
    final p = ProductModel.fromJson(_product());
    expect(p.id, 4);
    expect(p.productCode, 'MED-004');
    expect(p.manufacturer, 'Asia Pharma');
    expect(p.barcode, '6291000000134');
    expect(p.imageUrl, endsWith('med-004.jpg'));
    expect(p.category.id, 3);
    expect(p.category.parent?.id, 1);
    expect(p.category.mainCategoryId, 1);
    expect(p.stockQuantity, 190);
    expect(p.minStockAlert, 30);
    expect(p.isLowStock, isFalse);
    expect(p.isActive, isTrue);
    expect(p.createdAt, DateTime.utc(2026, 12, 11, 19, 59, 28));
    expect(const MoneyFormatter().formatValue(p.prices.student.syp), '200 ل.س');
    expect(p.prices.student.syp.toDecimalString(), '199.5');
    expect(const MoneyFormatter().formatValue(p.prices.public.usd), r'$1.75');
    expect(p.toJson().toString(), isNot(contains('cost')));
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
        'category': {'id': 7, 'name': 'x', 'parent': null},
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

  group('price group', () {
    ProductModel inCategory(Map<String, Object?> category) =>
        ProductModel.fromJson({..._product(), 'category': category});

    test('without price_group or a map entry: unknown, all four', () {
      final p = ProductModel.fromJson(_product());
      expect(p.priceGroup, isNull);
      expect(p.shownPrices.map((s) => s.tier), PricingTier.values);
      expect(p.priceFor(CustomerRole.pharmacist).tier, PricingTier.pharmacist);
    });

    test('price_group on the parent or the category is used', () {
      final dental = inCategory({
        'id': 3,
        'name': 'x',
        'parent': {'id': 1, 'name': 'y', 'price_group': 'dental'},
      });
      expect(dental.priceGroup, PriceGroup.dental);
      expect(dental.shownPrices.map((s) => s.tier), [
        PricingTier.student,
        PricingTier.doctor,
      ]);
      expect(dental.shownPrices.last.price, dental.prices.doctor);
      final forPublic = dental.priceFor(CustomerRole.public);
      expect(forPublic.tier, PricingTier.doctor);
      expect(forPublic.price, dental.prices.doctor);

      final pharmacy = inCategory({
        'id': 3,
        'name': 'x',
        'price_group': 'pharmacy',
        'parent': null,
      });
      expect(pharmacy.priceGroup, PriceGroup.pharmacy);
      expect(pharmacy.priceFor(CustomerRole.student).tier, PricingTier.public);
    });

    test('an unknown price_group value counts as not sent', () {
      final p = inCategory({'id': 3, 'name': 'x', 'price_group': 'vet'});
      expect(p.category.priceGroup, isNull);
      expect(p.priceGroup, isNull);
    });
  });

  test('the category tree example parses with two levels', () {
    final tree = [
      for (final row
          in apiData('03_categories/categories_tree__success_200')!
              as List<Object?>)
        CategoryTreeModel.fromJson(row! as Map<String, Object?>),
    ];
    expect(tree.first.type, CategoryType.category);
    expect(tree.first.parentId, isNull);
    final sub = tree.first.subcategories.first;
    expect(sub.type, CategoryType.subcategory);
    expect(sub.parentId, tree.first.id);
    expect(sub.subcategories, isEmpty);
    expect(CategoryTreeModel.fromJson(tree.first.toJson()), tree.first);
  });
}
