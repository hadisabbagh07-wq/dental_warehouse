import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/catalog_app.dart' show ScriptedCatalogRepo;

const _debounce = Duration(milliseconds: 20);
const _wait = Duration(milliseconds: 60);

void main() {
  late ScriptedCatalogRepo repo;
  setUp(
    () => repo = ScriptedCatalogRepo(FakeCatalogRepo(latency: Duration.zero)),
  );

  SaleProductSearchCubit build() =>
      SaleProductSearchCubit(repo, debounce: _debounce);

  blocTest<SaleProductSearchCubit, SaleProductSearchState>(
    'finds by product code after the debounce',
    build: build,
    act: (c) => c.textChanged(' CMP-101 '),
    wait: _wait,
    expect: () => [
      const SaleProductSearchState.searching('CMP-101'),
      isA<SaleSearchResults>()
          .having((s) => s.hits.single.productCode, 'code', 'CMP-101')
          .having((s) => s.fromCache, 'cache', isFalse),
    ],
  );

  test('asks the type-ahead once per pause, never the product list', () async {
    final cubit = build()
      ..textChanged('C')
      ..textChanged('CM')
      ..textChanged('CMP-101');
    await Future<void>.delayed(_wait);
    expect(repo.searches, ['CMP-101']);
    expect(repo.queries, isEmpty);
    await cubit.close();
  });

  test('a slow older answer never replaces a newer one', () async {
    final cubit = build()..textChanged('CMP-101');
    await Future<void>.delayed(_wait);
    final gate = repo.gate = Completer<void>();
    cubit.textChanged('CMP-102');
    await Future<void>.delayed(_wait);
    // The answer for CMP-102 is held; a new text supersedes it.
    repo.gate = null;
    cubit.textChanged('CMP-103');
    await Future<void>.delayed(_wait);
    gate.complete();
    await Future<void>.delayed(_wait);
    expect(
      cubit.state,
      isA<SaleSearchResults>().having((s) => s.query, 'query', 'CMP-103'),
    );
    await cubit.close();
  });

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
