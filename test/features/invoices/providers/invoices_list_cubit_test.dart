import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/invoices_app.dart';

const _offline = ApiError(ApiErrorType.network);
const _server = ApiError(ApiErrorType.server, statusCode: 500);

DateTime _clock() => DateTime.utc(2026, 12, 9, 10, 15);
final _today = DateTime(2026, 12, 9);
final _yesterday = DateTime(2026, 12, 8);

ScriptedInvoiceReader _reader({int pageSize = 20}) {
  final perms = defaultPermissionsFor(Role.worker);
  return ScriptedInvoiceReader(
    FakeInvoicesRepo(
      permissions: () async => perms,
      catalog: FakeProductsRepo(
        permissions: () async => perms,
        latency: Duration.zero,
      ),
      latency: Duration.zero,
      clock: _clock,
      pageSize: pageSize,
    ),
  );
}

InvoicesListCubit _cubit(ScriptedInvoiceReader r) =>
    InvoicesListCubit(r, clock: _clock, debounce: Duration.zero);

List<String> _numbers(InvoicesListState s) => switch (s) {
  InvoicesListSuccess(:final invoices) => [for (final i in invoices) i.number],
  _ => const [],
};

TypeMatcher<InvoicesListSuccess> _success(List<String> numbers) =>
    isA<InvoicesListSuccess>().having(_numbers, 'numbers', numbers);

void main() {
  final todayQuery = InvoiceListQueryModel(day: _today);

  test('starts on today, with no filters', () {
    final c = _cubit(_reader());
    expect(c.state, InvoicesListState.initial(query: todayQuery));
    expect(c.today, _today);
    expect(c.state.filtered, isFalse);
  });

  blocTest<InvoicesListCubit, InvoicesListState>(
    "load: skeleton, then today's sales, newest first",
    build: () => _cubit(_reader()),
    act: (c) => c.load(),
    expect: () => [
      InvoicesListState.loading(query: todayQuery),
      _success(['S-000500', 'S-000499']),
    ],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'another day',
    build: () => _cubit(_reader()),
    act: (c) => c.setDay(DateTime(2026, 12, 8, 17)),
    expect: () => [
      InvoicesListState.loading(query: todayQuery.copyWith(day: _yesterday)),
      _success(['S-000498', 'S-000497']),
    ],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'the same day again does nothing',
    build: () => _cubit(_reader()),
    act: (c) => c.setDay(DateTime(2026, 12, 9, 23)),
    expect: () => const <InvoicesListState>[],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'D8: a search covers every date; clearing it returns to the day',
    build: () => _cubit(_reader()),
    act: (c) async {
      c.textChanged('  S-000495 ');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await c.clearSearch();
    },
    expect: () => [
      InvoicesListState.loading(query: todayQuery.copyWith(text: 'S-000495')),
      _success(['S-000495']),
      InvoicesListState.loading(query: todayQuery),
      _success(['S-000500', 'S-000499']),
    ],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'typing is debounced: only the last text is searched',
    build: () => InvoicesListCubit(
      _reader(),
      clock: _clock,
      debounce: const Duration(milliseconds: 50),
    ),
    act: (c) async {
      c
        ..textChanged('ل')
        ..textChanged('ليلى');
      await Future<void>.delayed(const Duration(milliseconds: 80));
    },
    expect: () => [
      InvoicesListState.loading(query: todayQuery.copyWith(text: 'ليلى')),
      _success(['S-000499', 'S-000495']),
    ],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'type and status chips toggle; clearing keeps the day',
    build: () => _cubit(_reader()),
    seed: () =>
        InvoicesListState.initial(query: todayQuery.copyWith(day: _yesterday)),
    act: (c) async {
      await c.toggleType(PaymentType.partial);
      await c.toggleType(PaymentType.partial);
      await c.toggleStatus(ReturnStatus.partial);
      await c.toggleStatus(ReturnStatus.none);
      await c.clearFilters();
    },
    expect: () => [
      isA<InvoicesListLoading>().having((s) => s.filtered, 'filtered', isTrue),
      _success(['S-000497']),
      isA<InvoicesListLoading>(),
      _success(['S-000498', 'S-000497']),
      isA<InvoicesListLoading>().having((s) => s.query.statuses, 'statuses', {
        ReturnStatus.partial,
      }),
      _success(['S-000498']),
      isA<InvoicesListLoading>().having((s) => s.filtered, 'filtered', isFalse),
      _success(['S-000498', 'S-000497']),
    ],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'filters that hide everything are empty, with the query',
    build: () => _cubit(_reader()),
    act: (c) => c.toggleStatus(ReturnStatus.full),
    expect: () => [
      isA<InvoicesListLoading>(),
      isA<InvoicesListEmpty>().having((s) => s.filtered, 'filtered', isTrue),
    ],
  );

  blocTest<InvoicesListCubit, InvoicesListState>(
    'paging: the next page is appended',
    build: () => _cubit(_reader(pageSize: 1)),
    act: (c) async {
      await c.load();
      await c.loadMore();
      await c.loadMore();
    },
    expect: () => [
      isA<InvoicesListLoading>(),
      _success(['S-000500']).having((s) => s.hasMore, 'hasMore', isTrue),
      isA<InvoicesListSuccess>().having((s) => s.loadingMore, 'more', isTrue),
      _success(['S-000500', 'S-000499'])
          .having((s) => s.hasMore, 'hasMore', isFalse),
    ],
  );

  group('failures', () {
    late ScriptedInvoiceReader reader;
    setUp(() => reader = _reader());

    blocTest<InvoicesListCubit, InvoicesListState>(
      'offline first load is a failure; retry loads',
      build: () => _cubit(reader..failure = _offline),
      act: (c) async {
        await c.load();
        reader.failure = null;
        await c.load();
      },
      expect: () => [
        isA<InvoicesListLoading>(),
        InvoicesListState.failure(error: _offline, query: todayQuery),
        isA<InvoicesListLoading>(),
        _success(['S-000500', 'S-000499']),
      ],
    );

    blocTest<InvoicesListCubit, InvoicesListState>(
      'a failed refresh keeps the rows with a stale error',
      build: () => _cubit(reader),
      act: (c) async {
        await c.load();
        reader.failure = _server;
        await c.refresh();
      },
      expect: () => [
        isA<InvoicesListLoading>(),
        _success(['S-000500', 'S-000499']),
        _success(['S-000500', 'S-000499'])
            .having((s) => s.staleError, 'stale', _server),
      ],
    );

    blocTest<InvoicesListCubit, InvoicesListState>(
      'a failed next page keeps the rows and says why',
      build: () => _cubit(reader = _reader(pageSize: 1)),
      act: (c) async {
        await c.load();
        reader.failure = _offline;
        await c.loadMore();
      },
      expect: () => [
        isA<InvoicesListLoading>(),
        _success(['S-000500']),
        isA<InvoicesListSuccess>().having((s) => s.loadingMore, 'more', isTrue),
        _success(['S-000500'])
            .having((s) => s.loadingMore, 'more', isFalse)
            .having((s) => s.staleError, 'stale', _offline),
      ],
    );
  });
}
