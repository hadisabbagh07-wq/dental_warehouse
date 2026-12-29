import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/product_json.dart';

void main() {
  test('a product without units (or from an older server) has none', () {
    final product = ProductModel.fromJson(productJson(1));
    expect(product.units, isEmpty);
    expect(product.stockBreakdown, isEmpty);
    expect(product.extraUnits, isEmpty);
  });

  test('v15 units and stock breakdown survive the cache; no cost is kept', () {
    final product = ProductModel.fromJson({
      ...productJson(1),
      'stock_breakdown': const [
        {'name': 'علبة', 'qty': 4},
        {'name': 'قطعة', 'qty': 3},
      ],
      'units': const [
        {
          'id': 1,
          'unit_id': 1,
          'name': 'قطعة',
          'factor': 1,
          'is_base': true,
          'barcode': 'P1',
          'prices': {
            'cost': {'usd': 0.5, 'syp': 80},
            'first': {'usd': 1, 'syp': 160},
            'second': {'usd': 2, 'syp': 320},
          },
        },
        {
          'id': 2,
          'unit_id': 2,
          'name': 'علبة',
          'factor': 10,
          'is_base': false,
          'barcode': null,
          'prices': {
            'first': {'usd': 9, 'syp': 1440},
            'second': {'usd': 18, 'syp': 2880},
          },
        },
      ],
    });
    expect(product.extraUnits.single.name, 'علبة');
    expect(product.baseUnit?.name, 'قطعة');
    expect(product.stockBreakdown.first.qty, 4);
    expect('${product.toJson()}', isNot(contains('cost')));
    expect(ProductModel.fromJson(product.toJson()), product);
    expect(
      ProductModel.fromJson({...product.toJson(), 'units': const <Object?>[]}),
      isNot(product),
    );
  });
}
