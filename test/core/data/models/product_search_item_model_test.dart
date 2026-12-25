import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

const _folder = '06_product_lookup_search_barcode_code_photo';

List<ProductSearchItemModel> _results(String name) => [
  for (final row in apiData('$_folder/$name')! as List<Object?>)
    ProductSearchItemModel.fromJson(row! as Map<String, Object?>),
];

void main() {
  test('every /products/search example parses as a plain list', () {
    final examples = allApiFixtures(folder: _folder)
        .where((f) => f.path.startsWith('/products/search') && f.status == 200);
    expect(examples, hasLength(6));
    var count = 0;
    for (final f in examples) {
      for (final row in f.response['data']! as List<Object?>) {
        ProductSearchItemModel.fromJson(row! as Map<String, Object?>)
            .validate();
        count++;
      }
    }
    expect(count, greaterThan(3));
  });

  test('one price for the tier asked, flat {tier, tier_label, usd, syp}', () {
    final item = _results('instant_search_arabic_prefix__success_200').single;
    expect(item.id, 4);
    expect(item.productCode, 'MED-004');
    expect(item.price.tier, PriceTier.first);
    expect(item.price.tierLabel, 'السعر الأول');
    expect(item.price.usd, MoneyValue.parse('1.75', Currency.usd));
    expect(item.price.pair.syp, MoneyValue.parse('230', Currency.syp));
    expect(item.stockStatus, StockStatus.inStock);
    expect(item.categoryKey, 'human');
    expect(item.priceCurrency, Currency.usd);
    expect(item.priceMissing, isFalse);
    expect(item.minPrice, isNull);
    expect(ProductSearchItemModel.fromJson(item.toJson()), item);
  });

  test('price_tier=second answers the second price', () {
    final items = _results(
      'instant_search_with_article_taa_marbuta_tier_price__success_200',
    );
    expect(items, isNotEmpty);
    expect(items.every((i) => i.price.tier == PriceTier.second), isTrue);
  });

  test('no results is an empty list', () {
    expect(_results('instant_search_no_results__success_200'), isEmpty);
  });

  test('a missing price and a lowest price are read as sent', () {
    final row =
        (apiData('$_folder/instant_search_arabic_prefix__success_200')!
                    as List<Object?>)
                .single!
            as Map<String, Object?>;
    final item = ProductSearchItemModel.fromJson({
      ...row,
      'price_missing': true,
      'min_price': const {'usd': 9.45, 'syp': 1309.5},
    });
    expect(item.priceMissing, isTrue);
    expect(item.minPrice?.syp, MoneyValue.parse('1309.5', Currency.syp));
    expect(ProductSearchItemModel.fromJson(item.toJson()), item);
    expect(
      ProductSearchItemModel.fromJson(item.toJson()).hashCode,
      item.hashCode,
    );
  });

  test('the search result has only the category key, no category', () {
    final row =
        (apiData('$_folder/instant_search_arabic_prefix__success_200')!
                    as List<Object?>)
                .single!
            as Map<String, Object?>;
    expect(row.containsKey('category'), isFalse);
  });

  test('validate rejects data the app cannot trust', () {
    final row =
        (apiData('$_folder/instant_search_arabic_prefix__success_200')!
                    as List<Object?>)
                .single!
            as Map<String, Object?>;
    for (final patch in [
      {'id': 0},
      {'name': ' '},
      {'product_code': ''},
    ]) {
      expect(
        () => ProductSearchItemModel.fromJson({...row, ...patch}).validate(),
        throwsA(isA<InvalidDataException>()),
        reason: '$patch',
      );
    }
    expect(
      () => ProductSearchItemModel.fromJson({
        ...row,
        'price': const {'tier': 'third', 'usd': 1, 'syp': 10},
      }),
      throwsArgumentError,
    );
  });
}
