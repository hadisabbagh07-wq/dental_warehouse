import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/features/customers/data/dto/customer_dto.dart';
import 'package:dental_warehouse/features/customers/data/fake_customers.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> json([Map<String, Object?> extra = const {}]) => {
  'id': 4,
  'name': 'د. ليلى',
  'type': 'dentist',
  'phone': '0933456789',
  ...extra,
};

Future<Failure?> failureOf(Map<String, Object?> j) async =>
    (await runApiCall(() async => CustomerDto.fromJson(j).toDomain()))
        .failureOrNull;

void main() {
  test('a customer without credit_limit has a hidden limit', () {
    final c = CustomerDto.fromJson(json()).toDomain();
    expect(c.type, CustomerType.dentist);
    expect(c.creditLimit, isNull);
  });

  test('credit_limit with nulls means no limit in that currency', () {
    final c = CustomerDto.fromJson(
      json({
        'credit_limit': {'usd_cents': 5000, 'syp': null},
      }),
    ).toDomain();
    expect(c.creditLimit, const CreditLimit(usd: Money.usdCents(5000)));
  });

  test('every sample customer round-trips through the wire format', () {
    for (final c in fakeCustomers) {
      expect(
        CustomerDto.fromJson(CustomerDto.fromDomain(c).toJson()).toDomain(),
        c,
      );
    }
  });

  test('bad data becomes UnknownFailure', () async {
    for (final bad in [
      json({'type': 'hospital'}),
      json({'id': -1}),
      json({'name': ' '}),
      json({
        'credit_limit': {'usd_cents': -5},
      }),
      {'id': 1, 'name': 'x'},
    ]) {
      expect(await failureOf(bad), isA<UnknownFailure>(), reason: '$bad');
    }
  });
}
