import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/providers/purchases_list/purchases_list_state.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/purchases/providers/purchases_list/purchases_list_state.dart';

/// Purchase invoices on `GET /purchases` (admin), newest first: a search
/// (purchase number, supplier, supplier invoice number) after a short
/// pause, paging and retry. Never reads an amount.
class PurchasesListCubit extends Cubit<PurchasesListState> {
  new(this._repo, {this.debounce = const Duration(milliseconds: 300)})
    : super(const PurchasesListState.loading());

  final PurchasesRepo _repo;

  /// Wait after the last keystroke before searching.
  final Duration debounce;

  Timer? _debounceTimer;

  /// Only the newest request may change the state.
  int _request = 0;

  /// Loads the first page of the current search (also "retry").
  Future<void> load() => _firstPage(state.search);

  /// The search text changed. Searches after [debounce].
  void searchChanged(String text) {
    final trimmed = text.trim();
    _debounceTimer?.cancel();
    if (trimmed == state.search) return;
    _debounceTimer = Timer(debounce, () => unawaited(_firstPage(trimmed)));
  }

  Future<void> _firstPage(String search) async {
    final request = ++_request;
    emit(PurchasesListState.loading(search: search));
    final result = await _repo.purchases(PurchasesQueryRequest(search: search));
    if (isClosed || request != _request) return;
    emit(switch (result) {
      Success(:final data) when data.items.isEmpty => PurchasesListState.empty(
        search: search,
      ),
      Success(:final data) => PurchasesListState.success(
        purchases: data.items,
        search: search,
        page: data.pagination.currentPage,
        hasMore: data.pagination.hasMore,
      ),
      Failure(:final error) => PurchasesListState.failure(
        error: error,
        search: search,
      ),
    });
  }

  /// The next page, once at a time; a failure keeps the rows.
  Future<void> loadMore() async {
    final s = state;
    if (s is! PurchasesListSuccess || !s.hasMore || s.loadingMore) return;
    final request = ++_request;
    emit(s.copyWith(loadingMore: true, staleError: null));
    final result = await _repo.purchases(
      PurchasesQueryRequest(search: s.search, page: s.page + 1),
    );
    if (isClosed || request != _request) return;
    emit(switch (result) {
      Success(:final data) => s.copyWith(
        purchases: [...s.purchases, ...data.items],
        page: data.pagination.currentPage,
        hasMore: data.pagination.hasMore,
        loadingMore: false,
      ),
      Failure(:final error) => s.copyWith(
        loadingMore: false,
        staleError: error,
      ),
    });
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
