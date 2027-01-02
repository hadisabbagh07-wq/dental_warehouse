import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_options_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/providers/catalog/catalog_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_cubit.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockReader extends Mock implements CatalogReader;

const _offline = ApiError(ApiErrorType.network);

FakeCatalogRepo _fake() => FakeCatalogRepo(latency: Duration.zero);

List<int> _ids(CatalogState s) => switch (s) {
  CatalogSuccess(:final products) => [for (final p in products) p.id],
  _ => const [],
};

ProductsPageModel _page(List<int> ids, {DateTime? cachedAt}) =>
    ProductsPageModel(
      items: [for (final id in ids) fakeCatalog.firstWhere((p) => p.id == id)],
      pagination: Pagination(
        currentPage: 1,
        lastPage: 1,
        perPage: 15,
        total: ids.length,
      ),
      cachedAt: cachedAt,
    );

void main() {
  setUpAll(() => registerFallbackValue(const ProductsQueryRequest()));

  blocTest<CatalogCubit, CatalogState>(
    'load: skeleton, then the first page',
    build: () => CatalogCubit(_fake()),
    act: (c) => c.load(),
    expect: () => [
      const CatalogState.loading(query: CatalogSearchModel()),
      isA<CatalogSuccess>()
          .having((s) => s.products, 'products', hasLength(15))
          .having((s) => s.hasMore, 'hasMore', isTrue)
          .having((s) => s.cachedAt, 'cachedAt', isNull),
    ],
  );

  blocTest<CatalogCubit, CatalogState>(
    'an empty catalog is empty',
    build: () =>
        CatalogCubit(FakeCatalogRepo(seed: const [], latency: Duration.zero)),
    act: (c) => c.load(),
    expect: () => [
      const CatalogState.loading(query: CatalogSearchModel()),
      const CatalogState.empty(query: CatalogSearchModel()),
    ],
  );

  blocTest<CatalogCubit, CatalogState>(
    'a failure keeps the query for retry',
    build: () => CatalogCubit(_fake()..offline = true),
    act: (c) => c.load(),
    expect: () => [
      const CatalogState.loading(query: CatalogSearchModel()),
      const CatalogState.failure(error: _offline, query: CatalogSearchModel()),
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
      const CatalogState.loading(query: CatalogSearchModel(text: 'فوجي')),
      isA<CatalogSuccess>().having(_ids, 'ids', [4, 5]),
    ],
  );

  test('the default debounce is 300 ms', () {
    expect(CatalogCubit(_fake()).debounce, const Duration(milliseconds: 300));
  });

  test('the search becomes the Laravel query', () {
    expect(
      const CatalogSearchModel(
        text: ' فوجي ',
        mainCategoryId: 100,
        manufacturer: 'GC',
        lowStock: true,
        page: 2,
      ).toRequest(),
      const ProductsQueryRequest(
        search: 'فوجي',
        categoryId: 100,
        manufacturer: 'GC',
        lowStock: true,
        page: 2,
      ),
    );
    expect(
      const CatalogSearchModel(
        mainCategoryId: 100,
        subcategoryId: 2,
      ).toRequest().categoryId,
      2,
      reason: 'the subcategory is narrower',
    );
    expect(const CatalogSearchModel(text: '  ').toRequest().search, isNull);
    expect(
      const CatalogSearchModel(
        mainCategoryId: 1,
        subcategoryId: 2,
        manufacturer: 'x',
        lowStock: true,
      ).activeFilterCount,
      3,
    );
  });

  test('chips pick a main category or all; filters keep the text', () async {
    final cubit = CatalogCubit(_fake(), debounce: Duration.zero);
    addTearDown(cubit.close);
    await cubit.load();

    await cubit.selectCategory(fakePharmacyCategoryId);
    expect(_ids(cubit.state), [61, 62, 63, 64, 65, 66, 67]);

    cubit.textChanged('مضمضة');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(_ids(cubit.state), [65]);

    await cubit.applyFilters(
      const CatalogSearchModel(
        text: 'ignored',
        mainCategoryId: fakePharmacyCategoryId,
        subcategoryId: 202,
        page: 4,
      ),
    );
    expect(cubit.state.query.text, 'مضمضة');
    expect(cubit.state.query.page, 1);
    expect(cubit.state, isA<CatalogEmpty>(), reason: 'no mouthwash there');

    await cubit.selectCategory(null);
    expect(cubit.state.query.mainCategoryId, isNull);
    expect(cubit.state.query.subcategoryId, isNull);
    expect(_ids(cubit.state), [65]);

    await cubit.applyFilters(const CatalogSearchModel(lowStock: true));
    expect(cubit.state.query.activeFilterCount, 1);
    expect(_ids(cubit.state), [65], reason: 'out of stock counts as low');

    await cubit.clearFilters();
    expect(cubit.state.query, const CatalogSearchModel(text: 'مضمضة'));
  });

  group('subcategory chips', () {
    const inPharmacy = CatalogSearchModel(
      text: 'ملغ',
      mainCategoryId: fakePharmacyCategoryId,
    );
    final antibiotics = inPharmacy.copyWith(subcategoryId: 202);
    CatalogState shown(CatalogSearchModel query) =>
        CatalogState.success(products: const [], query: query, hasMore: false);

    blocTest<CatalogCubit, CatalogState>(
      'a subcategory narrows its main category and keeps the text',
      build: () => CatalogCubit(_fake()),
      seed: () => shown(inPharmacy.copyWith(page: 3)),
      act: (c) => c.selectSubcategory(202),
      expect: () => [
        CatalogState.loading(query: antibiotics),
        isA<CatalogSuccess>()
            .having((s) => s.query, 'query', antibiotics)
            .having(
              (s) => s.products.map((p) => p.category.id).toSet(),
              'subcategories',
              {202},
            ),
      ],
    );

    blocTest<CatalogCubit, CatalogState>(
      '"الكل" clears the subcategory and keeps the main category',
      build: () => CatalogCubit(_fake()),
      seed: () => shown(antibiotics),
      act: (c) => c.selectSubcategory(null),
      expect: () => [
        const CatalogState.loading(query: inPharmacy),
        isA<CatalogSuccess>()
            .having((s) => s.query, 'query', inPharmacy)
            .having(
              (s) => s.products.map((p) => p.category.id).toSet(),
              'subcategories',
              hasLength(greaterThan(1)),
            ),
      ],
    );

    for (final (name, mainId) in [
      ('another main category', fakeDentalCategoryId),
      ('all main categories', null),
    ]) {
      blocTest<CatalogCubit, CatalogState>(
        '$name clears the subcategory',
        build: () => CatalogCubit(_fake()),
        seed: () => shown(antibiotics),
        act: (c) => c.selectCategory(mainId),
        expect: () {
          final query = CatalogSearchModel(text: 'ملغ', mainCategoryId: mainId);
          return [
            CatalogState.loading(query: query),
            isA<CatalogState>().having((s) => s.query, 'query', query),
          ];
        },
      );
    }

    blocTest<CatalogCubit, CatalogState>(
      'the filter sheet and the chips change the same query',
      build: () => CatalogCubit(_fake()),
      seed: () => shown(inPharmacy),
      act: (c) async {
        await c.applyFilters(antibiotics.copyWith(lowStock: true));
        await c.selectSubcategory(null);
      },
      skip: 2,
      expect: () {
        final query = inPharmacy.copyWith(lowStock: true);
        return [
          CatalogState.loading(query: query),
          isA<CatalogState>().having((s) => s.query, 'query', query),
        ];
      },
    );
  });

  group('pages without a product to show', () {
    late _MockReader reader;
    ProductsPageModel at(int page, List<int> ids, {int unreadable = 0}) =>
        ProductsPageModel(
          items: _page(ids).items,
          pagination: Pagination(
            currentPage: page,
            lastPage: 3,
            perPage: 15,
            total: 45,
          ),
          unreadable: unreadable,
        );
    void answers(List<ProductsPageModel> pages) {
      reader = _MockReader();
      when(() => reader.products(any())).thenAnswer((call) async {
        final q = call.positionalArguments.single as ProductsQueryRequest;
        return Success(pages[q.page - 1]);
      });
    }

    test('load goes on to the first page with one', () async {
      answers([
        at(1, const [], unreadable: 1),
        at(2, const []),
        at(3, const [1, 2]),
      ]);
      final cubit = CatalogCubit(reader);
      addTearDown(cubit.close);
      await cubit.load();
      expect(_ids(cubit.state), [1, 2]);
      final s = cubit.state as CatalogSuccess;
      expect((s.query.page, s.hasMore, s.unreadable), (3, false, 1));
    });

    test('loadMore skips one and adds up what could not be read', () async {
      answers([
        at(1, const [1], unreadable: 1),
        at(2, const []),
        at(3, const [2], unreadable: 2),
      ]);
      final cubit = CatalogCubit(reader);
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.loadMore();
      expect(_ids(cubit.state), [1, 2]);
      final s = cubit.state as CatalogSuccess;
      expect((s.query.page, s.hasMore, s.unreadable), (3, false, 3));
    });

    test('all pages hidden: the catalog is empty', () async {
      answers([at(1, const []), at(2, const []), at(3, const [])]);
      final cubit = CatalogCubit(reader);
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state, isA<CatalogEmpty>());
      verify(() => reader.products(any())).called(3);
    });
  });

  test('loadMore appends the next page, then stops', () async {
    final cubit = CatalogCubit(_fake());
    addTearDown(cubit.close);
    await cubit.load();
    for (var i = 0; i < 5; i++) {
      await cubit.loadMore();
    }
    expect(_ids(cubit.state), hasLength(67));
    expect((cubit.state as CatalogSuccess).hasMore, isFalse);
    expect(_ids(cubit.state), isNot(contains(68)));
  });

  test('a failed refresh or next page keeps the list with a banner', () async {
    final repo = _fake();
    final cubit = CatalogCubit(repo);
    addTearDown(cubit.close);
    await cubit.load();
    repo.offline = true;
    await cubit.refresh();
    expect(_ids(cubit.state), hasLength(15));
    expect((cubit.state as CatalogSuccess).staleError, _offline);
    await cubit.loadMore();
    expect(_ids(cubit.state), hasLength(15));
    expect((cubit.state as CatalogSuccess).loadingMore, isFalse);
    repo.offline = false;
    await cubit.refresh();
    expect((cubit.state as CatalogSuccess).staleError, isNull);
  });

  test('a next page after a failed one clears the banner', () async {
    final repo = _fake();
    final cubit = CatalogCubit(repo);
    addTearDown(cubit.close);
    await cubit.load();
    repo.offline = true;
    await cubit.loadMore();
    expect((cubit.state as CatalogSuccess).staleError, _offline);
    repo.offline = false;
    await cubit.loadMore();
    final s = cubit.state as CatalogSuccess;
    expect(_ids(s), hasLength(30));
    expect(s.staleError, isNull);
  });

  test('cached (offline) data is marked with its age', () async {
    final at = DateTime.utc(2026, 12, 13, 7);
    final reader = _MockReader();
    when(() => reader.products(any()))
        .thenAnswer((_) async => Success(_page([1, 2], cachedAt: at)));
    final cubit = CatalogCubit(reader);
    addTearDown(cubit.close);
    await cubit.load();
    expect((cubit.state as CatalogSuccess).cachedAt, at);
  });

  test('a slow old search never overwrites a newer one', () async {
    final slow = Completer<ApiResult<ProductsPageModel>>();
    final reader = _MockReader();
    when(() => reader.products(any())).thenAnswer((inv) {
      final q = inv.positionalArguments.single as ProductsQueryRequest;
      if (q.categoryId == null) return slow.future;
      return Future.syncValue(Success(_page([4])));
    });
    final cubit = CatalogCubit(reader);
    addTearDown(cubit.close);
    unawaited(cubit.load());
    await cubit.selectCategory(fakeDentalCategoryId);
    slow.complete(Success(_page([1, 2, 3])));
    await Future<void>.delayed(Duration.zero);
    expect(_ids(cubit.state), [4]);
  });

  group('CatalogFiltersCubit', () {
    test('loads the tree and manufacturers once', () async {
      final cubit = CatalogFiltersCubit(_fake());
      addTearDown(cubit.close);
      final states = <CatalogFiltersState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.load();
      await cubit.load();
      await sub.cancel();
      expect(states.first, const CatalogFiltersState.loading());
      final options = (states.last as CatalogFiltersSuccess).options;
      expect(states, hasLength(2));
      expect(options.categories, fakeCategoryTree);
      expect(options.manufacturers, contains('GSK'));
      expect(options.subcategoriesOf(fakePharmacyCategoryId), hasLength(3));
      expect(options.subcategoriesOf(null), isEmpty);
    });

    blocTest<CatalogFiltersCubit, CatalogFiltersState>(
      'failure',
      build: () {
        final repo = _MockReader();
        when(repo.categories).thenAnswer((_) async => const Failure(_offline));
        when(repo.manufacturers).thenAnswer((_) async => const []);
        return CatalogFiltersCubit(repo);
      },
      act: (c) => c.load(),
      expect: () => [
        const CatalogFiltersState.loading(),
        const CatalogFiltersState.failure(_offline),
      ],
    );

    test('manufacturers are read again before the sheet opens', () async {
      final repo = _MockReader();
      when(repo.categories).thenAnswer((_) async => Success(fakeCategoryTree));
      var names = <String>[];
      when(repo.manufacturers).thenAnswer((_) async => names);
      final cubit = CatalogFiltersCubit(repo);
      addTearDown(cubit.close);
      await cubit.refreshManufacturers();
      expect(cubit.state, const CatalogFiltersState.initial());
      await cubit.load();
      names = ['GC', 'GSK'];
      await cubit.refreshManufacturers();
      final options = (cubit.state as CatalogFiltersSuccess).options;
      expect(options.manufacturers, ['GC', 'GSK']);
      expect(options, isA<CatalogOptionsModel>());
    });
  });
}
