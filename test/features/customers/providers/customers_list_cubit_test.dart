import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customers_list/customers_list_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customers_list/customers_list_state.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements CustomersRepo;

const _offline = ApiError(ApiErrorType.network);

FakeCustomersRepo _fake({int pageSize = 20}) => FakeCustomersRepo(
  permissions: () async => defaultPermissionsFor(Role.worker),
  latency: Duration.zero,
  pageSize: pageSize,
);

List<CustomerId> _ids(CustomersListState s) => switch (s) {
  CustomersListSuccess(:final customers) => [for (final c in customers) c.id],
  _ => const [],
};

const _onePage = Pagination(currentPage: 1, lastPage: 1, perPage: 20, total: 1);

void main() {
  blocTest<CustomersListCubit, CustomersListState>(
    'load: skeleton, then the first page',
    build: () => CustomersListCubit(_fake(pageSize: 3)),
    act: (c) => c.load(),
    expect: () => [
      const CustomersListState.loading(),
      isA<CustomersListSuccess>()
          .having((s) => s.customers, 'customers', hasLength(3))
          .having((s) => s.hasMore, 'hasMore', isTrue)
          .having((s) => s.page, 'page', 1),
    ],
  );

  blocTest<CustomersListCubit, CustomersListState>(
    'no customers at all is empty with a blank query',
    build: () => CustomersListCubit(
      FakeCustomersRepo(
        permissions: () async => const {},
        seed: const [],
        latency: Duration.zero,
      ),
    ),
    act: (c) => c.load(),
    expect: () => [
      const CustomersListState.loading(),
      const CustomersListState.empty(),
    ],
  );

  blocTest<CustomersListCubit, CustomersListState>(
    'search waits for the debounce and uses the last text only',
    build: () =>
        CustomersListCubit(_fake(), debounce: const Duration(milliseconds: 20)),
    act: (c) async {
      c
        ..queryChanged('ح')
        ..queryChanged(' حداد ');
      await Future<void>.delayed(const Duration(milliseconds: 60));
    },
    expect: () => [
      const CustomersListState.loading(query: 'حداد'),
      isA<CustomersListSuccess>()
          .having(_ids, 'ids', [const CustomerId(2)])
          .having((s) => s.query, 'query', 'حداد'),
    ],
  );

  blocTest<CustomersListCubit, CustomersListState>(
    'no results keeps the query; clearSearch lists everyone again',
    build: () => CustomersListCubit(_fake(), debounce: Duration.zero),
    act: (c) async {
      c.queryChanged('لا يوجد');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await c.clearSearch();
    },
    expect: () => [
      const CustomersListState.loading(query: 'لا يوجد'),
      const CustomersListState.empty(query: 'لا يوجد'),
      const CustomersListState.loading(),
      isA<CustomersListSuccess>().having(
        (s) => s.customers,
        'customers',
        hasLength(fakeCustomers.length),
      ),
    ],
  );

  blocTest<CustomersListCubit, CustomersListState>(
    'loadMore appends the next page until there is no more',
    build: () => CustomersListCubit(_fake(pageSize: 3)),
    act: (c) async {
      await c.load();
      await c.loadMore();
      await c.loadMore();
      await c.loadMore(); // no more: ignored
    },
    skip: 2,
    expect: () => [
      isA<CustomersListSuccess>().having((s) => s.loadingMore, 'more', isTrue),
      isA<CustomersListSuccess>()
          .having((s) => s.customers, 'customers', hasLength(6))
          .having((s) => s.loadingMore, 'more', isFalse),
      isA<CustomersListSuccess>().having((s) => s.loadingMore, 'more', isTrue),
      isA<CustomersListSuccess>()
          .having((s) => s.customers, 'n', hasLength(fakeCustomers.length))
          .having((s) => s.hasMore, 'hasMore', isFalse),
    ],
  );

  group('failures', () {
    late FakeCustomersRepo repo;
    setUp(() => repo = _fake(pageSize: 3));

    blocTest<CustomersListCubit, CustomersListState>(
      'a first-page failure is a failure state; retry recovers',
      build: () => CustomersListCubit(repo..offline = true),
      act: (c) async {
        await c.load();
        repo.offline = false;
        await c.load();
      },
      expect: () => [
        const CustomersListState.loading(),
        const CustomersListState.failure(error: _offline),
        const CustomersListState.loading(),
        isA<CustomersListSuccess>(),
      ],
    );

    blocTest<CustomersListCubit, CustomersListState>(
      'refresh and next page failures keep the list and set staleError',
      build: () => CustomersListCubit(repo),
      act: (c) async {
        await c.load();
        repo.offline = true;
        await c.refresh();
        await c.loadMore();
      },
      skip: 2,
      expect: () => [
        isA<CustomersListSuccess>()
            .having((s) => s.customers, 'kept', hasLength(3))
            .having((s) => s.staleError, 'stale', _offline),
        isA<CustomersListSuccess>()
            .having((s) => s.loadingMore, 'more', isTrue)
            .having((s) => s.staleError, 'cleared', isNull),
        isA<CustomersListSuccess>()
            .having((s) => s.customers, 'kept', hasLength(3))
            .having((s) => s.loadingMore, 'more', isFalse)
            .having((s) => s.staleError, 'stale', _offline),
      ],
    );

    test('a next page after a failed one clears the banner', () async {
      final c = CustomersListCubit(repo);
      addTearDown(c.close);
      await c.load();
      repo.offline = true;
      await c.loadMore();
      expect((c.state as CustomersListSuccess).staleError, _offline);
      repo.offline = false;
      await c.loadMore();
      final s = c.state as CustomersListSuccess;
      expect(_ids(s), hasLength(6));
      expect(s.staleError, isNull);
    });
  });

  test('a slow answer to an older search never replaces a newer one', () async {
    final repo = _MockRepo();
    final slow = PageData(items: [fakeCustomers[0]], pagination: _onePage);
    final fast = PageData(items: [fakeCustomers[1]], pagination: _onePage);
    when(() => repo.list(query: 'a')).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      return Success(slow);
    });
    when(() => repo.list(query: 'b')).thenAnswer((_) async => Success(fast));
    final cubit = CustomersListCubit(repo, debounce: Duration.zero);
    addTearDown(cubit.close);

    cubit.queryChanged('a');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    cubit.queryChanged('b');
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(_ids(cubit.state), [fakeCustomers[1].id]);
    expect(cubit.state.query, 'b');
  });

  test('close cancels a pending search', () async {
    final repo = _MockRepo();
    final cubit = CustomersListCubit(
      repo,
      debounce: const Duration(milliseconds: 20),
    )..queryChanged('x');
    await cubit.close();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    verifyNever(() => repo.list(query: any(named: 'query')));
  });

  blocTest<CustomersListCubit, CustomersListState>(
    'a price tier chip lists only that tier and keeps it on refresh',
    build: () => CustomersListCubit(_fake()),
    act: (c) async {
      await c.load();
      await c.priceTierChanged(PriceTier.second);
      await c.refresh();
    },
    skip: 3,
    expect: () => [
      isA<CustomersListSuccess>()
          .having(_ids, 'ids', [
            const CustomerId(3),
            const CustomerId(6),
            const CustomerId(7),
          ])
          .having((s) => s.priceTier, 'tier', PriceTier.second)
          .having((s) => s.isFiltered, 'filtered', isTrue),
    ],
  );

  blocTest<CustomersListCubit, CustomersListState>(
    'no match for a tier is empty with that tier; clear shows everyone',
    build: () => CustomersListCubit(
      FakeCustomersRepo(
        permissions: () async => const {},
        seed: [fakeCustomers.first],
        latency: Duration.zero,
      ),
    ),
    act: (c) async {
      await c.priceTierChanged(PriceTier.second);
      await c.clearSearch();
    },
    expect: () => [
      const CustomersListState.loading(priceTier: PriceTier.second),
      const CustomersListState.empty(priceTier: PriceTier.second),
      const CustomersListState.loading(),
      isA<CustomersListSuccess>()
          .having(_ids, 'ids', [const CustomerId(1)])
          .having((s) => s.priceTier, 'tier', isNull),
    ],
  );
}
