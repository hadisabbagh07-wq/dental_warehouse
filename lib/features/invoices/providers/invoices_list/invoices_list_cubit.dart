import 'dart:async';

import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_number.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The invoices list on `GET /invoices`, newest first: a worker gets only
/// their own invoices, an admin all of them (the server decides). A search
/// matches the invoice number and the customer's name or shop; a whole
/// invoice number is looked up with `GET /invoices/number/{n}`, so another
/// seller's invoice shows why it can't open. An optional date range,
/// paging, refresh and retry.
class InvoicesListCubit extends Cubit<InvoicesListState> {
  new(
    this._reader, {
    this._clock = DateTime.now,
    this.debounce = const Duration(milliseconds: 300),
  }) : super(const InvoicesListState.initial());

  final InvoiceReader _reader;
  final DateTime Function() _clock;

  /// Wait after the last keystroke before searching.
  final Duration debounce;

  Timer? _debounceTimer;

  /// Only the newest request may change the state.
  int _request = 0;

  /// Today on this device, at midnight (the range picker ends there).
  DateTime get today {
    final now = _clock().toLocal();
    return DateTime(now.year, now.month, now.day);
  }

  /// Loads the first page of the current query (also "retry").
  Future<void> load() => _firstPage(state.query, showSkeleton: true);

  /// Pull to refresh: keeps the rows on screen until the answer comes.
  Future<void> refresh() =>
      _firstPage(state.query, showSkeleton: state is! InvoicesListSuccess);

  /// The search text changed. Searches after [debounce].
  void textChanged(String text) {
    final trimmed = text.trim();
    _debounceTimer?.cancel();
    if (trimmed == state.query.text) return;
    _debounceTimer = Timer(
      debounce,
      () => unawaited(_apply(state.query.copyWith(text: trimmed))),
    );
  }

  /// Clears the search at once.
  Future<void> clearSearch() {
    _debounceTimer?.cancel();
    return _apply(state.query.copyWith(text: ''));
  }

  /// Whole days from [from] to [to], both included.
  Future<void> setRange(DateTime from, DateTime to) =>
      _apply(state.query.copyWith(from: _day(from), to: _day(to)));

  Future<void> clearRange() =>
      _apply(state.query.copyWith(from: null, to: null));

  /// "الديون": only final invoices not fully paid, or every invoice.
  Future<void> setDebtsOnly({required bool on}) =>
      _apply(state.query.copyWith(debtsOnly: on));

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _apply(InvoicesListQuery query) =>
      _firstPage(query, showSkeleton: true);

  Future<void> _firstPage(
    InvoicesListQuery query, {
    required bool showSkeleton,
  }) async {
    final request = ++_request;
    if (showSkeleton) emit(InvoicesListState.loading(query: query));
    if (invoiceNumberIn(query.text) case final number?) {
      return await _byNumber(query, number, request);
    }
    final result = await _read(query, 1);
    if (isClosed || request != _request) return;
    final current = state;
    switch (result) {
      case Success(:final data) when data.items.isEmpty:
        emit(InvoicesListState.empty(query: query));
      case Success(:final data):
        emit(
          InvoicesListState.success(
            invoices: data.items,
            query: query,
            page: data.pagination.currentPage,
            hasMore: data.pagination.hasMore,
          ),
        );
      case Failure(:final error)
          when current is InvoicesListSuccess && current.query == query:
        emit(current.copyWith(staleError: error));
      case Failure(:final error):
        emit(InvoicesListState.failure(error: error, query: query));
    }
  }

  /// One page without drafts and cancelled drafts, which are not invoices.
  /// A page that held nothing else makes way for the next one.
  Future<ApiResult<PageData<InvoiceModel>>> _read(
    InvoicesListQuery query,
    int page,
  ) async {
    final result = await _reader.invoices(_queryFor(query, page));
    if (result case Success(:final data)) {
      final rows = [
        for (final i in data.items)
          if (i.isInvoice) i,
      ];
      if (rows.isEmpty && data.items.isNotEmpty && data.pagination.hasMore) {
        return await _read(query, page + 1);
      }
      return Success(PageData(items: rows, pagination: data.pagination));
    }
    return result;
  }

  Future<void> _byNumber(
    InvoicesListQuery query,
    String number,
    int request,
  ) async {
    final result = await _reader.byNumber(number);
    if (isClosed || request != _request) return;
    emit(switch (result) {
      Success(:final data) when !data.isInvoice => InvoicesListState.empty(
        query: query,
      ),
      Success(:final data) => InvoicesListState.success(
        invoices: [data],
        query: query,
        page: 1,
        hasMore: false,
      ),
      Failure(:final error) when error.type == ApiErrorType.permission =>
        InvoicesListState.foreign(query: query, number: number),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        InvoicesListState.empty(query: query),
      Failure(:final error) => InvoicesListState.failure(
        error: error,
        query: query,
      ),
    });
  }

  static InvoicesQueryRequest _queryFor(InvoicesListQuery q, int page) =>
      InvoicesQueryRequest(
        search: q.searching ? q.text : null,
        status: q.debtsOnly ? InvoiceStatus.finalized : null,
        paymentStatus: q.debtsOnly ? InvoicesQueryRequest.debts : null,
        dateFrom: q.from,
        dateTo: q.to,
        page: page,
      );

  /// Loads the next page when the user nears the end of the list.
  Future<void> loadMore() async {
    final current = state;
    if (current is! InvoicesListSuccess ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }
    final request = ++_request;
    emit(current.copyWith(loadingMore: true, staleError: null));
    final result = await _read(current.query, current.page + 1);
    if (isClosed || request != _request) return;
    switch (result) {
      case Success(:final data):
        emit(
          current.copyWith(
            invoices: [...current.invoices, ...data.items],
            page: data.pagination.currentPage,
            hasMore: data.pagination.hasMore,
            loadingMore: false,
            staleError: null,
          ),
        );
      case Failure(:final error):
        emit(current.copyWith(loadingMore: false, staleError: error));
    }
  }

  @override
  Future<void> close() async {
    _debounceTimer?.cancel();
    await super.close();
  }
}
