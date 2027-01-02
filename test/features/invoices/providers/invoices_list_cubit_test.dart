import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show admin, worker;

const _offline = ApiError(ApiErrorType.network);

/// The fake server, with every list paged by [perPage] and a switch to
/// fail every call.
final class _Reader implements InvoiceReader {
  new(this.inner, {this.perPage});

  final FakeSalesRepo inner;
  final int? perPage;
  ApiError? failure;
  final List<InvoicesQueryRequest> queries = [];
  final List<String> numbers = [];

  @override
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  ) async {
    queries.add(query);
    if (failure case final f?) return Failure(f);
    return await inner.invoices(
      perPage == null
          ? query
          : InvoicesQueryRequest(
              search: query.search,
              dateFrom: query.dateFrom,
              dateTo: query.dateTo,
              page: query.page,
              perPage: perPage!,
            ),
    );
  }

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) => inner.invoice(id);

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) async {
    numbers.add(invoiceNumber);
    if (failure case final f?) return Failure(f);
    return await inner.byNumber(invoiceNumber);
  }
}

/// A server that answers with [pages] as they are.
final class _Pages implements InvoiceReader {
  new(this.pages);

  final List<List<InvoiceModel>> pages;

  @override
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  ) async => Success(
    PageData(
      items: pages[query.page - 1],
      pagination: Pagination(
        currentPage: query.page,
        lastPage: pages.length,
        perPage: query.perPage,
        total: 0,
      ),
    ),
  );

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) => throw UnimplementedError();

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) async =>
      Success(
        pages
            .expand((p) => p)
            .firstWhere((i) => i.invoiceNumber == invoiceNumber),
      );
}

void main() {
  final now = DateTime.utc(2026, 12, 9, 10, 15);

  _Reader reader({bool asAdmin = false, int? perPage}) => _Reader(
    FakeSalesRepo(
      user: () => asAdmin ? admin : worker,
      latency: Duration.zero,
      now: () => now,
    ),
    perPage: perPage,
  );

  InvoicesListCubit cubit(_Reader r, {Duration debounce = Duration.zero}) {
    final c = InvoicesListCubit(r, clock: () => now, debounce: debounce);
    addTearDown(c.close);
    return c;
  }

  List<int> ids(InvoicesListState s) => switch (s) {
    InvoicesListSuccess(:final invoices) => [for (final i in invoices) i.id],
    _ => const [],
  };

  test('a worker gets their own invoices, newest first', () async {
    final r = reader();
    final c = cubit(r);
    final states = <InvoicesListState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, isA<InvoicesListLoading>());
    expect(ids(c.state), [502, 500, 498, 496, 495, 494]);
    expect(r.queries.single.search, isNull);
    expect(r.queries.single.dateFrom, isNull);
  });

  test('an admin gets every seller, newest first', () async {
    final c = cubit(reader(asAdmin: true));
    await c.load();
    expect(ids(c.state), [502, 501, 500, 499, 498, 497, 496, 495, 494]);
  });

  test('a search by customer name goes to the server as search', () async {
    final r = reader();
    final c = cubit(r)..textChanged(' ليلى ');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(r.queries.last.search, 'ليلى');
    expect(ids(c.state), [500, 495, 494]);
    expect(c.state.query.text, 'ليلى');
  });

  test('typing is debounced: only the last text is searched', () async {
    final r = reader();
    final c = cubit(r, debounce: const Duration(milliseconds: 20));
    await c.load();
    c
      ..textChanged('ل')
      ..textChanged('لي')
      ..textChanged('ليلى');
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect([for (final q in r.queries) q.search], [null, 'ليلى']);
    expect(ids(c.state), [500, 495, 494]);
  });

  test('a whole invoice number is looked up by number', () async {
    final r = reader();
    final c = cubit(r);
    await c.load();
    c.textChanged('inv-202612-00498');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(r.numbers, ['INV-202612-00498']);
    expect(ids(c.state), [498]);
  });

  test("another seller's number: foreign; an unknown one: empty", () async {
    final c = cubit(reader())..textChanged('INV-202612-00497');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      c.state,
      isA<InvoicesListForeign>().having(
        (s) => s.number,
        'number',
        'INV-202612-00497',
      ),
    );
    c.textChanged('INV-202612-09999');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.state, isA<InvoicesListEmpty>());
    await c.clearSearch();
    expect(ids(c.state), hasLength(6));
  });

  test('a date range sends whole days and can be cleared', () async {
    final r = reader();
    final c = cubit(r);
    await c.setRange(DateTime(2026, 12, 7, 15), DateTime(2026, 12, 8, 9));
    expect(r.queries.last.dateFrom, DateTime(2026, 12, 7));
    expect(r.queries.last.dateTo, DateTime(2026, 12, 8));
    expect(r.queries.last.toJson()['date_from'], '2026-12-07');
    expect(ids(c.state), [500, 498]);
    await c.setRange(DateTime(2026, 11), DateTime(2026, 11, 2));
    expect(c.state, isA<InvoicesListEmpty>());
    expect(c.state.query.hasRange, isTrue);
    await c.clearRange();
    expect(r.queries.last.dateFrom, isNull);
    expect(ids(c.state), hasLength(6));
  });

  test('pages: the next page is added at the end', () async {
    final r = reader(perPage: 4);
    final c = cubit(r);
    await c.load();
    expect(ids(c.state), [502, 500, 498, 496]);
    expect((c.state as InvoicesListSuccess).hasMore, isTrue);
    await c.loadMore();
    expect(ids(c.state), [502, 500, 498, 496, 495, 494]);
    expect((c.state as InvoicesListSuccess).hasMore, isFalse);
    await c.loadMore();
    expect(r.queries, hasLength(2));
  });

  test('offline: failure; a failed refresh keeps the rows', () async {
    final r = reader()..failure = _offline;
    final c = cubit(r);
    await c.load();
    expect(
      c.state,
      const InvoicesListState.failure(
        error: _offline,
        query: InvoicesListQuery(),
      ),
    );
    r.failure = null;
    await c.load();
    r.failure = _offline;
    await c.refresh();
    final s = c.state as InvoicesListSuccess;
    expect(s.invoices, hasLength(6));
    expect(s.staleError, _offline);
  });

  test('a failed next page keeps the rows and says why', () async {
    final r = reader(perPage: 4);
    final c = cubit(r);
    await c.load();
    r.failure = _offline;
    await c.loadMore();
    final s = c.state as InvoicesListSuccess;
    expect(ids(s), [502, 500, 498, 496]);
    expect(s.loadingMore, isFalse);
    expect(s.hasMore, isTrue);
    expect(s.staleError, _offline);
    r.failure = null;
    await c.loadMore();
    expect(ids(c.state), hasLength(6));
    expect((c.state as InvoicesListSuccess).staleError, isNull);
  });

  group('drafts are not invoices, whatever the server lists', () {
    InvoiceModel row(int id, String status, {bool finalized = false}) =>
        InvoiceModel.fromJson({
          'id': id,
          'invoice_number': 'INV-202612-00$id',
          'status': status,
          'exchange_rate': 133,
          'totals': const {
            'adjusted': {'usd': 1, 'syp': 130},
          },
          'payment': const {
            'status': 'unpaid',
            'paid': {'usd': 0, 'syp': 0},
            'due': {'usd': 1, 'syp': 130},
          },
          'returns': const {
            'window_days': 30,
            'returned': {'usd': 0, 'syp': 0},
          },
          'reissue': const <String, Object?>{},
          'finalized_at': finalized ? '2026-12-09T09:00:00+00:00' : null,
        });
    final draft = row(603, 'draft');
    final cancelledDraft = row(602, 'cancelled');
    final cancelledInvoice = row(601, 'cancelled', finalized: true);
    final sold = row(600, 'final', finalized: true);

    InvoicesListCubit listing(List<List<InvoiceModel>> pages) {
      final c = InvoicesListCubit(_Pages(pages), debounce: Duration.zero);
      addTearDown(c.close);
      return c;
    }

    test('a draft and a cancelled draft are left out; a cancelled '
        'invoice stays', () async {
      final c = listing([
        [draft, cancelledDraft, cancelledInvoice, sold],
      ]);
      await c.load();
      expect(ids(c.state), [601, 600]);
    });

    test('a page of drafts only: the next page is read', () async {
      final c = listing([
        [draft, cancelledDraft],
        [sold],
      ]);
      await c.load();
      expect(ids(c.state), [600]);
      expect((c.state as InvoicesListSuccess).hasMore, isFalse);
    });

    test('nothing but drafts: empty', () async {
      final c = listing([
        [draft],
        [cancelledDraft],
      ]);
      await c.load();
      expect(c.state, isA<InvoicesListEmpty>());
    });

    test('the next pages leave them out too', () async {
      final c = listing([
        [sold],
        [cancelledDraft, cancelledInvoice],
      ]);
      await c.load();
      await c.loadMore();
      expect(ids(c.state), [600, 601]);
    });

    test("a draft's number finds nothing", () async {
      final c = listing([
        [draft],
      ])..textChanged('INV-202612-00603');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(c.state, isA<InvoicesListEmpty>());
    });
  });

  test('"الديون" asks for unpaid final invoices, and off again', () async {
    final r = reader(asAdmin: true);
    final c = InvoicesListCubit(r, clock: () => now);
    addTearDown(c.close);
    await c.load();
    await c.setDebtsOnly(on: true);
    expect(r.queries.last.toJson(), {
      'status': 'final',
      'payment_status': 'unpaid,partial',
      'page': 1,
      'per_page': 15,
    });
    expect(c.state.query.debtsOnly, isTrue);
    for (final i in (c.state as InvoicesListSuccess).invoices) {
      expect(i.payment.due.usd.isZero, isFalse);
    }
    await c.setDebtsOnly(on: false);
    expect(r.queries.last.toJson().keys, isNot(contains('payment_status')));
  });
}
