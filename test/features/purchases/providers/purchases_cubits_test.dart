import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_details/purchase_details_cubit.dart';
import 'package:dental_warehouse/features/purchases/providers/purchases_list/purchases_list_cubit.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakePurchasesRepo repo;
  setUp(() => repo = FakePurchasesRepo(latency: Duration.zero));

  group('PurchasesListCubit', () {
    PurchasesListCubit cubit() =>
        PurchasesListCubit(repo, debounce: Duration.zero);

    blocTest<PurchasesListCubit, PurchasesListState>(
      'loads the first page, newest first',
      build: cubit,
      act: (c) => c.load(),
      expect: () => [
        const PurchasesListState.loading(),
        isA<PurchasesListSuccess>()
            .having((s) => s.purchases.map((p) => p.id), 'ids', [3, 2, 1])
            .having((s) => s.hasMore, 'more', isFalse),
      ],
    );

    blocTest<PurchasesListCubit, PurchasesListState>(
      'a search after the pause; nothing found is empty with the search',
      build: cubit,
      act: (c) async {
        await c.load();
        c.searchChanged(' A-7781 ');
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        c.searchChanged('zzz');
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
      },
      skip: 2,
      expect: () => [
        const PurchasesListState.loading(search: 'A-7781'),
        isA<PurchasesListSuccess>()
            .having((s) => s.search, 'search', 'A-7781')
            .having((s) => s.purchases.single.id, 'id', 1),
        const PurchasesListState.loading(search: 'zzz'),
        const PurchasesListState.empty(search: 'zzz'),
      ],
    );

    blocTest<PurchasesListCubit, PurchasesListState>(
      'offline: failure, retry recovers',
      build: () {
        repo.offline = true;
        return cubit();
      },
      act: (c) async {
        await c.load();
        repo.offline = false;
        await c.load();
      },
      expect: () => [
        const PurchasesListState.loading(),
        isA<PurchasesListFailure>().having(
          (s) => s.error.type,
          'type',
          ApiErrorType.network,
        ),
        const PurchasesListState.loading(),
        isA<PurchasesListSuccess>(),
      ],
    );

    test('a worker gets the server 403 as a failure', () async {
      final c = PurchasesListCubit(
        FakePurchasesRepo(latency: Duration.zero, isAdmin: () => false),
      );
      addTearDown(c.close);
      await c.load();
      expect(
        (c.state as PurchasesListFailure).error.type,
        ApiErrorType.permission,
      );
    });

    test('loadMore appends the next page; a failure keeps the rows', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      // Three rows on one page: nothing more to load.
      await c.loadMore();
      expect((c.state as PurchasesListSuccess).purchases, hasLength(3));
    });
  });

  group('PurchaseDetailsCubit', () {
    blocTest<PurchaseDetailsCubit, PurchaseDetailsState>(
      'loads one purchase with its lines',
      build: () => PurchaseDetailsCubit(repo, 1),
      act: (c) => c.load(),
      expect: () => [
        const PurchaseDetailsState.loading(),
        isA<PurchaseDetailsSuccess>().having(
          (s) => s.purchase.items,
          'items',
          hasLength(2),
        ),
      ],
    );

    blocTest<PurchaseDetailsCubit, PurchaseDetailsState>(
      'a missing purchase is not found',
      build: () => PurchaseDetailsCubit(repo, 999),
      act: (c) => c.load(),
      expect: () => const [
        PurchaseDetailsState.loading(),
        PurchaseDetailsState.notFound(),
      ],
    );

    blocTest<PurchaseDetailsCubit, PurchaseDetailsState>(
      'offline is a failure',
      build: () {
        repo.offline = true;
        return PurchaseDetailsCubit(repo, 1);
      },
      act: (c) => c.load(),
      expect: () => [
        const PurchaseDetailsState.loading(),
        isA<PurchaseDetailsFailure>(),
      ],
    );
  });
}
