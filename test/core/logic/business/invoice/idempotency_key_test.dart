import 'dart:math';

import 'package:dental_warehouse/core/logic/business/invoice/idempotency_key.dart';
import 'package:flutter_test/flutter_test.dart';

final _v4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  test('is a lowercase UUID version 4 (RFC 9562)', () {
    for (var seed = 0; seed < 200; seed++) {
      expect(newIdempotencyKey(Random(seed)), matches(_v4));
    }
  });

  test('the same seed gives the same key; different seeds differ', () {
    expect(newIdempotencyKey(Random(7)), newIdempotencyKey(Random(7)));
    final keys = {for (var s = 0; s < 500; s++) newIdempotencyKey(Random(s))};
    expect(keys, hasLength(500));
  });
}
