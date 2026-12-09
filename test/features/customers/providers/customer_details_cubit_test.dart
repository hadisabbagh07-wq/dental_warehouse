import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customer_details/customer_details_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customer_details/customer_details_state.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:flutter_test/flutter_test.dart';

FakeCustomersRepo _repo(Role role) => FakeCustomersRepo(
  permissions: () async => defaultPermissionsFor(role),
  latency: Duration.zero,
);

CustomerDetailsCubit _cubit(FakeCustomersRepo repo, int id) =>
    CustomerDetailsCubit(repo, repo, CustomerId(id));

void main() {
  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'admin: loads with the credit limit',
    build: () => _cubit(_repo(Role.admin), 1),
    act: (c) => c.load(),
    expect: () => [
      const CustomerDetailsState.loading(),
      CustomerDetailsState.success(customer: fakeCustomers.first),
    ],
  );

  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'worker: the server leaves the credit limit out',
    build: () => _cubit(_repo(Role.worker), 1),
    act: (c) => c.load(),
    skip: 1,
    expect: () => [
      CustomerDetailsState.success(
        customer: fakeCustomers.first.copyWith(creditLimit: null),
      ),
    ],
  );

  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'a missing customer is notFound',
    build: () => _cubit(_repo(Role.admin), 999),
    act: (c) => c.load(),
    expect: () => [
      const CustomerDetailsState.loading(),
      const CustomerDetailsState.notFound(),
    ],
  );

  late FakeCustomersRepo offlineRepo;
  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'offline is a failure; retry recovers; a failed reload keeps the page',
    setUp: () => offlineRepo = _repo(Role.admin)..offline = true,
    build: () => _cubit(offlineRepo, 1),
    act: (c) async {
      await c.load();
      offlineRepo.offline = false;
      await c.load();
      offlineRepo.offline = true;
      await c.load();
    },
    expect: () => [
      const CustomerDetailsState.loading(),
      const CustomerDetailsState.failure(ApiError(ApiErrorType.network)),
      const CustomerDetailsState.loading(),
      CustomerDetailsState.success(customer: fakeCustomers.first),
      CustomerDetailsState.success(
        customer: fakeCustomers.first,
        actionError: const ApiError(ApiErrorType.network),
      ),
    ],
  );

  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'admin deletes: deleting, then deleted',
    build: () => _cubit(_repo(Role.admin), 2),
    act: (c) async {
      await c.load();
      await c.delete();
    },
    skip: 2,
    expect: () => [
      CustomerDetailsState.success(customer: fakeCustomers[1], deleting: true),
      const CustomerDetailsState.deleted(),
    ],
  );

  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'a refused delete keeps the page with the error',
    build: () => _cubit(
      FakeCustomersRepo(
        // Can view but not delete, as the server would answer 403.
        permissions: () async => {Permission.manageCustomers},
        latency: Duration.zero,
      ),
      2,
    ),
    act: (c) async {
      await c.load();
      await c.delete();
    },
    skip: 3,
    expect: () => [
      isA<CustomerDetailsSuccess>()
          .having((s) => s.deleting, 'deleting', isFalse)
          .having((s) => s.actionError?.type, 'error', ApiErrorType.permission),
    ],
  );

  blocTest<CustomerDetailsCubit, CustomerDetailsState>(
    'delete before load does nothing',
    build: () => _cubit(_repo(Role.admin), 2),
    act: (c) => c.delete(),
    expect: () => <CustomerDetailsState>[],
  );
}
