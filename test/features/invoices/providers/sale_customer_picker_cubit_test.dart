import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_customer_picker/sale_customer_picker_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeCustomersRepo repo;

  setUp(
    () => repo = FakeCustomersRepo(
      permissions: () async => defaultPermissionsFor(Role.worker),
      latency: Duration.zero,
    ),
  );

  SaleCustomerPickerCubit build() =>
      SaleCustomerPickerCubit(repo, debounce: Duration.zero);

  blocTest<SaleCustomerPickerCubit, SaleCustomerPickerState>(
    'opens on the first page of customers',
    build: build,
    act: (c) => c.start(),
    expect: () => [
      isA<SaleCustomerPickerResults>()
          .having((s) => s.query, 'query', '')
          .having((s) => s.customers, 'customers', isNotEmpty),
    ],
  );

  blocTest<SaleCustomerPickerCubit, SaleCustomerPickerState>(
    'searches by name; only the latest search answers',
    build: build,
    act: (c) async {
      c
        ..textChanged('xyz')
        ..textChanged('ليلى');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    },
    expect: () => [
      const SaleCustomerPickerState.loading('xyz'),
      const SaleCustomerPickerState.loading('ليلى'),
      isA<SaleCustomerPickerResults>().having(
        (s) => s.customers.map((c) => c.name),
        'names',
        ['د. ليلى حداد'],
      ),
    ],
  );

  blocTest<SaleCustomerPickerCubit, SaleCustomerPickerState>(
    'no match is empty',
    build: build,
    act: (c) async {
      c.textChanged('zzzz');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    },
    skip: 1,
    expect: () => [const SaleCustomerPickerState.empty('zzzz')],
  );

  blocTest<SaleCustomerPickerCubit, SaleCustomerPickerState>(
    'offline fails; retry loads the same search',
    build: build,
    act: (c) async {
      repo.offline = true;
      await c.start();
      repo.offline = false;
      await c.retry();
    },
    expect: () => [
      isA<SaleCustomerPickerFailure>().having(
        (s) => s.error.type,
        'type',
        ApiErrorType.network,
      ),
      const SaleCustomerPickerState.loading(''),
      isA<SaleCustomerPickerResults>(),
    ],
  );
}
