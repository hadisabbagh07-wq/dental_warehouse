import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/catalog_app.dart' show ScriptedProductsRepo;

const _debounce = Duration(milliseconds: 20);
const _wait = Duration(milliseconds: 60);

void main() {
  late ScriptedProductsRepo repo;
  setUp(
    () => repo = ScriptedProductsRepo(
      FakeProductsRepo(
        permissions: () async => const {},
        latency: Duration.zero,
      ),
    ),
  );

  SaleProductSearchCubit build() =>
      SaleProductSearchCubit(repo, debounce: _debounce);

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'finds by SKU after the debounce',
    build: build,
    act: (c) => c.textChanged(' CMP-101 '),
    wait: _wait,
    expect: () => [
      const SaleProductSearchState.searching('CMP-101'),
      isA<SaleSearchResults>()
          .having((s) => s.products.single.sku, 'sku', 'CMP-101')
          .having((s) => s.fromCache, 'cache', isFalse),
    ],
  );

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'only the last text is searched',
    build: build,
    act: (c) => c
      ..textChanged('CMP')
      ..textChanged('CMP-102'),
    wait: _wait,
    expect: () => [
      const SaleProductSearchState.searching('CMP'),
      const SaleProductSearchState.searching('CMP-102'),
      isA<SaleSearchResults>().having((s) => s.query, 'query', 'CMP-102'),
    ],
  );

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'no match is empty; clearing goes back to idle',
    build: build,
    act: (c) async {
      c.textChanged('لا يوجد');
      await Future<void>.delayed(_wait);
      c.clear();
    },
    expect: () => [
      const SaleProductSearchState.searching('لا يوجد'),
      const SaleProductSearchState.empty('لا يوجد'),
      const SaleProductSearchState.idle(),
    ],
  );

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'answers from the device cache are flagged',
    build: build,
    setUp: () => repo.cachedAt = DateTime.utc(2026, 12, 8),
    act: (c) => c.textChanged('CMP-101'),
    wait: _wait,
    skip: 1,
    expect: () => [
      isA<SaleSearchResults>().having((s) => s.fromCache, 'cache', isTrue),
    ],
  );

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'a failure can be retried',
    build: build,
    setUp: () => repo.failure = const ApiError(ApiErrorType.network),
    act: (c) async {
      c.textChanged('CMP-101');
      await Future<void>.delayed(_wait);
      repo.failure = null;
      await c.retry();
    },
    expect: () => [
      const SaleProductSearchState.searching('CMP-101'),
      const SaleProductSearchState.failure(
        'CMP-101',
        ApiError(ApiErrorType.network),
      ),
      const SaleProductSearchState.searching('CMP-101'),
      isA<SaleSearchResults>(),
    ],
  );

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'retry does nothing unless the last search failed',
    build: build,
    act: (c) => c.retry(),
    expect: () => const <SaleProductSearchState>[],
  );
}
