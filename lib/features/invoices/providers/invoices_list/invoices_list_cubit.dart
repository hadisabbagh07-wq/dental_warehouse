import 'dart:async';

import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The invoices list (D8): today by default, another day from the day
/// chip, a search by number or customer across every date, type and
/// return-status chips, paging, refresh and retry.
class InvoicesListCubit extends Cubit<InvoicesListState> {
  new(
    this._reader, {
    DateTime Function() clock = DateTime.now,
    this.debounce = const Duration(milliseconds: 300),
  }) : _clock = clock,
       super(InvoicesListState.initial(query: _todayQuery(clock)));

  final InvoiceReader _reader;
  final DateTime Function() _clock;

  /// Wait after the last keystroke before searching.
  final Duration debounce;

  Timer? _debounceTimer;

  /// Only the newest request may change the state.
  int _request = 0;

  static InvoiceListQueryModel _todayQuery(DateTime Function() clock) =>
      InvoiceListQueryModel(day: dayOf(clock()));

  /// The local calendar day of [time], at midnight.
  static DateTime dayOf(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Today on this device, for the day chip ("اليوم", "أمس").
  DateTime get today => dayOf(_clock());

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

  /// Clears the search at once; the list goes back to the chosen day.
  Future<void> clearSearch() {
    _debounceTimer?.cancel();
    return _apply(state.query.copyWith(text: ''));
  }

  Future<void> setDay(DateTime day) {
    final d = dayOf(day);
    if (d == state.query.day) return Future.value();
    return _apply(state.query.copyWith(day: d));
  }

  Future<void> toggleType(PaymentType type) {
    final types = {...state.query.types};
    if (!types.remove(type)) types.add(type);
    return _apply(state.query.copyWith(types: types));
  }

  /// [status] is `partial` or `full`; `none` is not a filter.
  Future<void> toggleStatus(ReturnStatus status) {
    if (status == ReturnStatus.none) return Future.value();
    final statuses = {...state.query.statuses};
    if (!statuses.remove(status)) statuses.add(status);
    return _apply(state.query.copyWith(statuses: statuses));
  }

  /// Turns every type and status chip off (keeps the day and search).
  Future<void> clearFilters() =>
      _apply(state.query.copyWith(types: const {}, statuses: const {}));

  Future<void> _apply(InvoiceListQueryModel query) =>
      _firstPage(query.copyWith(page: 1), showSkeleton: true);

  Future<void> _firstPage(
    InvoiceListQueryModel query, {
    required bool showSkeleton,
  }) async {
    final request = ++_request;
    final q = query.copyWith(page: 1);
    if (showSkeleton) emit(InvoicesListState.loading(query: q));
    final result = await _reader.list(q);
    if (isClosed || request != _request) return;
    final current = state;
    switch (result) {
      case Success(:final data) when data.invoices.isEmpty:
        emit(InvoicesListState.empty(query: q));
      case Success(:final data):
        emit(
          InvoicesListState.success(
            invoices: data.invoices,
            query: q,
            page: data.page,
            hasMore: data.hasMore,
          ),
        );
      case Failure(:final error)
          when current is InvoicesListSuccess && current.query == q:
        emit(current.copyWith(staleError: error));
      case Failure(:final error):
        emit(InvoicesListState.failure(error: error, query: q));
    }
  }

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
    final result = await _reader.list(
      current.query.copyWith(page: current.page + 1),
    );
    if (isClosed || request != _request) return;
    switch (result) {
      case Success(:final data):
        emit(
          current.copyWith(
            invoices: [...current.invoices, ...data.invoices],
            page: data.page,
            hasMore: data.hasMore,
            loadingMore: false,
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
