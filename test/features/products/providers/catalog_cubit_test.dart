import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/providers/catalog/catalog_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockReader extends Mock implements ProductsReader;

class _MockFilters extends Mock implements CatalogFiltersRepo;

const _offline = ApiError(ApiErrorType.network);

FakeProductsRepo _fake({int pageSize = 20}) => FakeProductsRepo(
  permissions: () async => const {},
  latency: Duration.zero,
  pageSize: pageSize,
);

List<int> _ids(CatalogState s) => switch (s) {
  CatalogSuccess(:final products) => [for (final p in products) p.id.value],
  _ => const [],
};

void main() {
  setUpAll(() => registerFallbackValue(const CatalogQueryModel()));

  blocTest<CatalogCubit, CatalogState>(
    'load: skeleton, then the first page',
    build: () => CatalogCubit(_fake()),
    act: (c) => c.load(),
    expect: () => [
      const CatalogState.loading(query: CatalogQueryModel()),
      isA<CatalogSuccess>()
          .having((s) => s.products, 'products', hasLength(20))
          .having((s) => s.hasMore, 'hasMore', isTrue)
          .having((s) => s.cachedAt, 'cachedAt', isNull),
    ],
  );

  blocTest<CatalogCubit, CatalogState>(
    'an empty catalog is empty',
    build: () => CatalogCubit(
      FakeProductsRepo(
        permissions: () async => const {},
        seed: const [],
        latency: Duration.zero,
      ),
    ),
    act: (c) => c.load(),
    expect: () => [
      const CatalogState.loading(query: CatalogQueryModel()),
      const CatalogState.empty(query: CatalogQueryModel()),
    ],
  );

  blocTest<CatalogCubit, CatalogState>(
    'a failure keeps the query for retry',
    build: () => CatalogCubit(_fake()..offline = true),
    act: (c) => c.load(),
    expect: () => [
      const CatalogState.loading(query: CatalogQueryModel()),
      const CatalogState.failure(error: _offline, query: CatalogQueryModel()),
    ],
  );

  blocTest<CatalogCubit, CatalogState>(
    'search waits for the debounce and uses the last text only',
    build: () =>
        CatalogCubit(_fake(), debounce: const Duration(milliseconds: 20)),
    act: (c) async {
      c
        ..textChanged('فو')
        ..textChanged(' فوجي ');
      await Future<void>.delayed(const Duration(milliseconds: 60));
    },
    expect: () => [
      const CatalogState.loading(query: CatalogQueryModel(text: 'فوجي')),
      isA<CatalogSuccess>().having(_ids, 'ids', [4, 5]),
    ],
  );

  test('the default debounce is 300 ms', () {
    expect(CatalogCubit(_fake()).debounce, const Duration(milliseconds: 300));
  });

  test('chips pick one category or all; filters keep the text', () async {
    final cubit = CatalogCubit(_fake(), debounce: Duration.zero);
    addTearDown(cubit.close);
    await cubit.load();
    cubit.textChanged('سنابل');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.query.text, 'سنابل');

    await cubit.selectCategory(const CategoryId(2));
    expect(cubit.state.query.categories, {const CategoryId(2)});
    expect(cubit.state.query.text, 'سنابل');
    expect(_ids(cubit.state), [11, 12, 17]);

    await cubit.selectCategory(null);
    expect(cubit.state.query.categories, isEmpty);

    await cubit.applyFilters(
      const CatalogQueryModel(
        text: 'ignored',
        stock: {StockStatus.out},
        page: 4,
      ),
    );
    expect(cubit.state.query.text, 'سنابل');
    expect(cubit.state.query.page, 1);
    expect(cubit.state.query.activeFilterCount, 1);
    expect(cubit.state, isA<CatalogEmpty>(), reason: 'no out-of-stock burs');

    await cubit.clearFilters();
    expect(cubit.state.query, const CatalogQueryModel(text: 'سنابل'));
    expect(_ids(cubit.state), [11, 12, 17]);
  });

  test('loadMore appends the next page, then stops', () async {
    final cubit = CatalogCubit(_fake(pageSize: 25));
    addTearDown(cubit.close);
    await cubit.load();
    await cubit.loadMore();
    await cubit.loadMore();
    expect(_ids(cubit.state), [for (var i = 1; i <= 60; i++) i]);
    expect((cubit.state as CatalogSuccess).hasMore, isFalse);
    await cubit.loadMore();
    expect(_ids(cubit.state), hasLength(60));
  });

  test('a failed refresh or next page keeps the list with a banner', () async {
    final repo = _fake(pageSize: 25);
    final cubit = CatalogCubit(repo);
    addTearDown(cubit.close);
    await cubit.load();
    repo.offline = true;
    await cubit.refresh();
    expect(_ids(cubit.state), hasLength(25));
    expect((cubit.state as CatalogSuccess).staleError, _offline);
    await cubit.loadMore();
    expect(_ids(cubit.state), hasLength(25));
    expect((cubit.state as CatalogSuccess).loadingMore, isFalse);
    repo.offline = false;
    await cubit.refresh();
    expect((cubit.state as CatalogSuccess).staleError, isNull);
  });

  test('cached (offline) data is marked with its age', () async {
    final at = DateTime.utc(2026, 12, 9, 7);
    final reader = _MockReader();
    when(() => reader.list(any())).thenAnswer(
      (_) async => Success(
        ProductPageModel(
          products: fakeProducts.take(2).toList(),
          page: 1,
          hasMore: false,
          cachedAt: at,
        ),
      ),
    );
    final cubit = CatalogCubit(reader);
    addTearDown(cubit.close);
    await cubit.load();
    expect((cubit.state as CatalogSuccess).cachedAt, at);
  });

  test('a slow old search never overwrites a newer one', () async {
    final slow = Completer<ApiResult<ProductPageModel>>();
    final reader = _MockReader();
    when(() => reader.list(any())).thenAnswer((inv) {
      final q = inv.positionalArguments.single as CatalogQueryModel;
      if (q.categories.isEmpty) return slow.future;
      return Future.syncValue(
        Success(
          ProductPageModel(
            products: [fakeProducts[3]],
            page: 1,
            hasMore: false,
          ),
        ),
      );
    });
    final cubit = CatalogCubit(reader);
    addTearDown(cubit.close);
    unawaited(cubit.load());
    await cubit.selectCategory(const CategoryId(1));
    slow.complete(
      Success(
        ProductPageModel(products: fakeProducts, page: 1, hasMore: false),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(_ids(cubit.state), [4]);
  });

  group('CatalogFiltersCubit', () {
    blocTest<CatalogFiltersCubit, CatalogFiltersState>(
      'loads once',
      build: () => CatalogFiltersCubit(_fake()),
      act: (c) async {
        await c.load();
        await c.load();
      },
      expect: () => [
        const CatalogFiltersState.loading(),
        const CatalogFiltersState.success(fakeCatalogFilters),
      ],
    );

    blocTest<CatalogFiltersCubit, CatalogFiltersState>(
      'failure',
      build: () {
        final repo = _MockFilters();
        when(repo.filters).thenAnswer((_) async => const Failure(_offline));
        return CatalogFiltersCubit(repo);
      },
      act: (c) => c.load(),
      expect: () => [
        const CatalogFiltersState.loading(),
        const CatalogFiltersState.failure(_offline),
      ],
    );
  });
}
