import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/customers/data/models/customer_list_response_model.dart';
import 'package:dental_warehouse/features/customers/data/models/customer_response_model.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> json([Map<String, Object?> extra = const {}]) => {
  'id': 4,
  'name': 'د. ليلى',
  'type': 'dentist',
  'phone': '0933456789',
  ...extra,
};

Future<ApiError?> errorOf(Map<String, Object?> j) async =>
    (await ErrorHandler.guard(
      () async => CustomerResponseModel.fromJson(j).toCustomer(),
    )).errorOrNull;

void main() {
  test('a customer without credit_limit has a hidden limit', () {
    final c = CustomerResponseModel.fromJson(json()).toCustomer();
    expect(c.type, CustomerType.dentist);
    expect(c.creditLimit, isNull);
  });

  test('credit_limit with nulls means no limit in that currency', () {
    final c = CustomerResponseModel.fromJson(
      json({
        'credit_limit': {'usd_cents': 5000, 'syp': null},
      }),
    ).toCustomer();
    expect(c.creditLimit, const CreditLimit(usd: Money.usdCents(5000)));
  });

  test('every sample customer round-trips through the wire format', () {
    for (final c in fakeCustomers) {
      expect(
        CustomerResponseModel.fromJson(
          CustomerResponseModel.fromCustomer(c).toJson(),
        ).toCustomer(),
        c,
      );
    }
  });

  test('bad data becomes an unknown ApiError', () async {
    for (final bad in [
      json({'type': 'hospital'}),
      json({'id': -1}),
      json({'name': ' '}),
      json({
        'credit_limit': {'usd_cents': -5},
      }),
      {'id': 1, 'name': 'x'},
    ]) {
      expect((await errorOf(bad))?.type, ApiErrorType.unknown, reason: '$bad');
    }
  });

  test('a list response becomes a page; hasMore from last_page', () {
    final page = CustomerListResponseModel.fromJson({
      'data': [json()],
      'meta': {'current_page': 1, 'last_page': 2},
    }).toPage();
    expect(page.customers.single.id, const CustomerId(4));
    expect(page.page, 1);
    expect(page.hasMore, isTrue);
  });

  test('a bad page number becomes an unknown ApiError', () async {
    final result = await ErrorHandler.guard(
      () async => CustomerListResponseModel.fromJson({
        'data': <Object?>[],
        'meta': {'current_page': 0, 'last_page': 0},
      }).toPage(),
    );
    expect(result.errorOrNull?.type, ApiErrorType.unknown);
  });
}
