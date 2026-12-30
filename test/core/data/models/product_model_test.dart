import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/missing_prices.dart';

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
    expect(p.createdAt, DateTime.utc(2026, 12, 24, 18, 55, 8));
    expect(p.prices.first.syp.toDecimalString(), '230');
    expect(p.prices.second.syp.toDecimalString(), '190');
    expect(const MoneyFormatter().formatValue(p.prices.first.usd), r'$1.75');
    expect(p.prices.of(PriceTier.second), p.prices.second);
    expect(p.toJson().toString(), isNot(contains('cost')));
    expect(p.images.single.isPrimary, isTrue);
    expect(p.photoUrls, [p.imageUrl]);
    expect(p.categoryKey, 'human');
    expect(p.priceCurrency, Currency.usd);
    expect(p.missingPrices, isEmpty);
    expect(p.firstMaxDiscountPercent, isNull);
    expect(p.minPrices, const MinPricesModel());
  });

  test('a price that is not set yet: named in missing_prices, sent as 0', () {
    final p = ProductModel.fromJson(
      apiData(
            '04_products_stock/'
            'create_product_without_a_second_price__success_201',
          )!
          as Map<String, Object?>,
    )..validate();
    expect(p.missingPrices, {PriceTier.second});
    expect(p.prices.second.usd.isZero, isTrue);
    expect(p.categoryKey, isNull);
    expect(p.toJson()['missing_prices'], ['second']);
    // Never shown as 0: there is no price to show.
    expect(p.shownPrices.map((s) => s.price), [p.prices.first, null]);
    expect(ProductModel.fromJson(p.toJson()), p);
  });

  test('max discount: the percents and the lowest prices as sent', () {
    final p = ProductModel.fromJson(
      apiData(
            '04_products_stock/edit_product_details_and_max_discount_'
            'super_admin__success_200',
          )!
          as Map<String, Object?>,
    );
    expect(p.firstMaxDiscountPercent, 10);
    expect(p.secondMaxDiscountPercent, 5);
    expect(
      p.minPrices.of(PriceTier.first),
      MoneyPair.fromJson(const {'usd': 9.45, 'syp': 1260}),
    );
    expect(p.minPrices.of(PriceTier.second), isNotNull);
    expect(ProductModel.fromJson(p.toJson()), p);
    expect(ProductModel.fromJson(p.toJson()).hashCode, p.hashCode);
  });

  test('a SYP product keeps its exact lira price, not rounded to 10', () {
    final p = ProductModel.fromJson(
      apiData('04_products_stock/create_product_prices_in_syp__success_201')!
          as Map<String, Object?>,
    );
    expect(p.priceCurrency, Currency.syp);
    expect(p.prices.first.syp.toDecimalString(), '186');
  });

  test('unknown tiers and currencies are left out, not a crash', () {
    final p = ProductModel.fromJson({
      ..._product(),
      'missing_prices': const ['third', 'first'],
      'price_currency': 'eur',
      'min_prices': null,
    });
    expect(p.missingPrices, {PriceTier.first});
    expect(p.priceCurrency, isNull);
    expect(p.minPrices.first, isNull);
  });

  test('a server before v14 sends none of the new fields', () {
    final p = ProductModel.fromJson(
      _product()
        ..remove('images')
        ..remove('category_key')
        ..remove('price_currency')
        ..remove('missing_prices')
        ..remove('min_prices'),
    );
    expect(p.images, isEmpty);
    expect(p.categoryKey, isNull);
    expect(p.missingPrices, isEmpty);
    expect(p.photoUrls, hasLength(1));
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
        ProductModel.fromJson({
          ..._product()
            ..remove('category_key')
            ..remove('first_price_label')
            ..remove('second_price_label'),
          'category': category,
        });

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
        apiData(
              '04_products_stock/create_product_with_images_usd__success_201',
            )!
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
      expect(labs.priceLabels, PriceLabelSet.doctorPublic);
    });

    test('an unknown key gives the generic names', () {
      final p = inCategory({'id': 3, 'key': 'vet', 'name': 'x'});
      expect(p.priceLabels, PriceLabelSet.fallback);
    });
  });

  test('the category tree example: fixed keys, the price names sent', () {
    final tree = [
      for (final row
          in apiData('03_categories/categories_tree__success_200')!
              as List<Object?>)
        CategoryTreeModel.fromJson(row! as Map<String, Object?>),
    ];
    expect(tree.map((c) => c.key), ['human', 'labs', 'dental']);
    expect(tree.last.firstPriceLabel, 'طبيب');
    expect(tree.last.secondPriceLabel, 'طالب');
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

  test('a new line starts on the first price the product has', () {
    expect(fakeCatalog.first.startTier, PriceTier.first);
    expect(secondMissing.startTier, PriceTier.first);
    expect(firstMissing.startTier, PriceTier.second);
    expect(bothMissing.startTier, isNull);
  });

  group('recognition_texts', () {
    ProductModel read(Map<String, Object?> extra) =>
        ProductModel.fromJson({...fakeCatalog.first.toJson(), ...extra});

    test('kept with the product; a missing or null list is empty', () {
      final p = read({
        'recognition_texts': ['Filtek Z350', '7018A2'],
      });
      expect(p.recognitionTexts, ['Filtek Z350', '7018A2']);
      expect(ProductModel.fromJson(p.toJson()), p);
      expect(read({'recognition_texts': null}).recognitionTexts, isEmpty);
      final old = fakeCatalog.first.toJson()..remove('recognition_texts');
      expect(ProductModel.fromJson(old).recognitionTexts, isEmpty);
      expect(p, isNot(fakeCatalog.first));
    });

    test('warnings: texts or messages, never kept, never an error', () {
      final p = read({
        'warnings': [
          'النص مستخدم لمنتج آخر.',
          {
            'code': 'recognition_text_shared',
            'field': 'recognition_texts',
            'text': 'Filtek Z350 XT',
            'message': 'نص قصير.',
            'products_count': 1,
            'products': [
              {'id': 1, 'name': 'بانادول', 'product_code': 'MED-001'},
            ],
          },
          ' ',
          7,
        ],
      });
      expect(p.warnings, ['النص مستخدم لمنتج آخر.', 'نص قصير.']);
      expect(p.toJson(), isNot(contains('warnings')));
      expect(read({'warnings': 'x'}).warnings, isEmpty);
    });
  });
}
