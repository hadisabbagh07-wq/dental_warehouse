import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/decode_error.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/product_json.dart';

void main() {
  String describe(Map<String, Object?> json) {
    try {
      ProductModel.fromJson(json).validate();
    } on Object catch (e) {
      return describeDecodeError(e, json);
    }
    return 'ok';
  }

  test('a readable product', () => expect(describe(productJson(1)), 'ok'));

  test('names the full path of a nested field', () {
    final json = productJson(1);
    ((json['prices']! as Map)['second'] as Map)['usd'] = null;
    expect(describe(json), 'prices.second.usd: missing');
  });

  test('a missing object', () {
    expect(describe(productJson(1)..['category'] = null), 'category: missing');
    expect(
      describe(
        productJson(1)
          ..['prices'] = {
            'student': {'usd': 1, 'syp': 2},
          },
      ),
      'prices.first: missing',
    );
  });

  test('says the type, never the value', () {
    expect(
      describe(productJson(1)..['stock_quantity'] = 'secret-value'),
      'stock_quantity: unexpected String',
    );
    expect(
      describe(productJson(1)..['is_active'] = 7),
      'is_active: unexpected number',
    );
  });

  test('bad values without a field', () {
    expect(describe(productJson(1)..['name'] = ' '), 'invalid data');
    expect(describeDecodeError(StateError('x'), const {}), 'invalid data');
  });
}
