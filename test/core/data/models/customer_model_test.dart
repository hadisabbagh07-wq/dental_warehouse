import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

Map<String, Object?> _customer([Map<String, Object?> extra = const {}]) => {
  ...apiData('07_customers/show_customer__success_200')!
      as Map<String, Object?>,
  ...extra,
};

Future<ApiError?> _errorOf(Map<String, Object?> json) async =>
    (await ErrorHandler.guard(
      () async => CustomerModel.fromJson(json)..validate(),
    )).errorOrNull;

void main() {
  test('every customer in the collection examples parses', () {
    var count = 0;
    for (final f in allApiFixtures()) {
      if (!f.name.startsWith('07_customers/')) continue;
      final data = f.response['data'];
      final rows = switch (data) {
        {'items': final List<Object?> items} => items,
        {'price_tier': _} => [data],
        _ => const <Object?>[],
      };
      for (final row in rows.cast<Map<String, Object?>>()) {
        CustomerModel.fromJson(row).validate();
        count++;
      }
    }
    expect(count, greaterThan(4));
  });

  test('reads price_tier, its label and shop_name; blanks may be null', () {
    final c = CustomerModel.fromJson(
      apiData('07_customers/create_customer_without_shop_student__success_201')!
          as Map<String, Object?>,
    )..validate();
    expect(c.id, const CustomerId(12));
    expect(c.priceTier, PriceTier.first);
    expect(c.priceTierLabel, 'السعر الأول');
    expect(c.shopName, isNull);
    expect(c.address, isNull);
    expect(c.createdAt, DateTime.utc(2026, 12, 17, 21, 57, 12));
  });

  test('every sample customer round-trips through the wire format', () {
    for (final c in fakeCustomers) {
      expect(CustomerModel.fromJson(c.toJson()), c);
    }
  });

  test('bad data becomes an unknown ApiError', () async {
    for (final bad in [
      _customer({'price_tier': 'third'}),
      _customer({'price_tier': null}),
      _customer({'id': -1}),
      _customer({'name': ' '}),
      _customer({'phone': ''}),
      {'id': 1, 'name': 'x'},
    ]) {
      expect((await _errorOf(bad))?.type, ApiErrorType.unknown, reason: '$bad');
    }
  });
}
