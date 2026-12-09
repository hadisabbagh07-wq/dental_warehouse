import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_state.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockReader extends Mock implements ProductsReader;

const _wait = Duration(milliseconds: 60);
const _debounce = Duration(milliseconds: 20);

FilterCountCubit _cubit([ProductsReader? reader]) => FilterCountCubit(
  reader ??
      FakeProductsRepo(
        permissions: () async => const {},
        latency: Duration.zero,
      ),
  debounce: _debounce,
);

void main() {
  late _MockReader reader;
  setUpAll(() => registerFallbackValue(const CatalogQueryModel()));

  blocTest<FilterCountCubit, FilterCountState>(
    'counts every match, not just the first page',
    build: _cubit,
    act: (c) => c.count(const CatalogQueryModel()),
    wait: _wait,
    expect: () => [
      const FilterCountState.counting(),
      const FilterCountState.counted(60),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'quick changes: one request, the last draft; the old count stays shown',
    build: _cubit,
    seed: () => const FilterCountState.counted(60),
    act: (c) {
      c
        ..count(const CatalogQueryModel(stock: {StockStatus.low}))
        ..count(const CatalogQueryModel(stock: {StockStatus.out}));
    },
    wait: _wait,
    // The second "counting" equals the first, so it is not emitted again.
    expect: () => [
      const FilterCountState.counting(last: 60),
      const FilterCountState.counted(5),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'counts with the search text, from page 1',
    build: () {
      reader = _MockReader();
      when(() => reader.list(any())).thenAnswer(
        (_) async => const Success(
          ProductPageModel(products: [], page: 1, hasMore: false, total: 2),
        ),
      );
      return _cubit(reader);
    },
    act: (c) => c.count(const CatalogQueryModel(text: 'فيلتك', page: 3)),
    wait: _wait,
    verify: (_) {
      final query =
          verify(() => reader.list(captureAny())).captured.single
              as CatalogQueryModel;
      expect(query, const CatalogQueryModel(text: 'فيلتك'));
    },
    expect: () => [
      const FilterCountState.counting(),
      const FilterCountState.counted(2),
    ],
  );

  blocTest<FilterCountCubit, FilterCountState>(
    'offline or no total from the server: unavailable',
    build: () {
      final reader = _MockReader();
      var calls = 0;
      when(() => reader.list(any())).thenAnswer(
        (_) async => calls++ == 0
            ? const Failure(ApiError(ApiErrorType.network))
            : const Success(
                ProductPageModel(products: [], page: 1, hasMore: false),
              ),
      );
      return _cubit(reader);
    },
    act: (c) async {
      c.count(const CatalogQueryModel());
      await Future<void>.delayed(_wait);
      c.count(const CatalogQueryModel());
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
      c.count(const CatalogQueryModel());
      await c.close();
    },
    wait: _wait,
    expect: () => [const FilterCountState.counting()],
  );
}
