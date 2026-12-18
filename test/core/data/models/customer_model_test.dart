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
        {'phone': _} => [data],
        _ => const <Object?>[],
      };
      for (final row in rows.cast<Map<String, Object?>>()) {
        CustomerModel.fromJson(row).validate();
        count++;
      }
    }
    expect(count, greaterThan(4));
  });

  test('v12 sends price_tier and no type: type is null, blanks may be '
      'null', () {
    final json =
        apiData(
              '07_customers/create_customer_without_shop_student__success_201',
            )!
            as Map<String, Object?>;
    expect(json, containsPair('price_tier', 'first'));
    final c = CustomerModel.fromJson(json)..validate();
    expect(c.id, const CustomerId(12));
    expect(c.type, isNull);
    expect(c.typeLabel, isNull);
    expect(c.shopName, isNull);
    expect(c.address, isNull);
    expect(c.createdAt, DateTime.utc(2026, 12, 17, 21, 57, 12));
    expect(c.toJson().containsKey('price_tier'), isFalse);
  });

  group('target contract: type and type_label (not in v12 yet)', () {
    for (final type in CustomerType.values) {
      test(type.name, () {
        final c = CustomerModel.fromJson(
          _customer({'type': type.name, 'type_label': fakeTypeLabels[type]}),
        )..validate();
        expect(c.type, type);
        expect(c.typeLabel, fakeTypeLabels[type]);
      });
    }

    test('lab is "مخبر"', () {
      expect(fakeTypeLabels[CustomerType.lab], 'مخبر');
    });

    test('an unknown type is null, not an error', () async {
      final json = _customer({'type': 'hospital'});
      expect(await _errorOf(json), isNull);
      expect(CustomerModel.fromJson(json).type, isNull);
    });
  });

  test('every sample customer round-trips through the wire format', () {
    for (final c in fakeCustomers) {
      expect(CustomerModel.fromJson(c.toJson()), c);
    }
  });

  test('bad data becomes an unknown ApiError', () async {
    for (final bad in [
      _customer({'id': -1}),
      _customer({'name': ' '}),
      _customer({'phone': ''}),
      {'id': 1, 'name': 'x'},
    ]) {
      expect((await _errorOf(bad))?.type, ApiErrorType.unknown, reason: '$bad');
    }
  });
}
