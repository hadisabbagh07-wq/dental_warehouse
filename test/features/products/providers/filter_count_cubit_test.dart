import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockReader extends Mock implements CatalogReader;

const _wait = Duration(milliseconds: 60);
const _debounce = Duration(milliseconds: 20);

FilterCountCubit _cubit([CatalogReader? reader]) => FilterCountCubit(
  reader ?? FakeCatalogRepo(latency: Duration.zero),
  debounce: _debounce,
);

ProductsPageModel _total(int total, {DateTime? cachedAt}) => ProductsPageModel(
  items: const [],
  pagination: Pagination(
    currentPage: 1,
    lastPage: 1,
    perPage: 15,
    total: total,
  ),
  cachedAt: cachedAt,
);

void main() {
  late _MockReader reader;
  setUpAll(() => registerFallbackValue(const ProductsQueryRequest()));

  final lowCount = fakeCatalog
      .where(
        (p) =>
            matchesProductsQuery(p, const ProductsQueryRequest(lowStock: true)),
      )
      .length;

  blocTest<FilterCountCubit, FilterCountState>(
    'counts every match, not just the first page',
    build: _cubit,
    act: (c) => c.count(const CatalogSearchModel()),
    wait: _wait,
    expect: () => [
      const FilterCountState.counting(),
      const FilterCountState.counted(67),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'quick changes: one request, the last draft; the old count stays shown',
    build: _cubit,
    seed: () => const FilterCountState.counted(67),
    act: (c) {
      c
        ..count(const CatalogSearchModel(mainCategoryId: 200))
        ..count(const CatalogSearchModel(lowStock: true));
    },
    wait: _wait,
    // The second "counting" equals the first, so it is not emitted again.
    expect: () => [
      const FilterCountState.counting(last: 67),
      FilterCountState.counted(lowCount),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'counts with the search text, from page 1',
    build: () {
      reader = _MockReader();
      when(() => reader.products(any()))
          .thenAnswer((_) async => Success(_total(2)));
      return _cubit(reader);
    },
    act: (c) => c.count(const CatalogSearchModel(text: 'فيلتك', page: 3)),
    wait: _wait,
    verify: (_) {
      final query =
          verify(() => reader.products(captureAny())).captured.single
              as ProductsQueryRequest;
      expect(query, const ProductsQueryRequest(search: 'فيلتك'));
    },
    expect: () => [
      const FilterCountState.counting(),
      const FilterCountState.counted(2),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'offline, or a count from the device cache: unavailable',
    build: () {
      final reader = _MockReader();
      var calls = 0;
      when(() => reader.products(any())).thenAnswer(
        (_) async => calls++ == 0
            ? const Failure(ApiError(ApiErrorType.network))
            : Success(_total(3, cachedAt: DateTime.utc(2026))),
      );
      return _cubit(reader);
    },
    act: (c) async {
      c.count(const CatalogSearchModel());
      await Future<void>.delayed(_wait);
      c.count(const CatalogSearchModel());
    },
    wait: _wait,
    expect: () => [
      const FilterCountState.counting(),
      const FilterCountState.unavailable(),
      const FilterCountState.counting(),
      const FilterCountState.unavailable(),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'closed before the debounce: no request, nothing more',
    build: _cubit,
    act: (c) async {
      c.count(const CatalogSearchModel());
      await c.close();
    },
    wait: _wait,
    expect: () => [const FilterCountState.counting()],
  );
}
