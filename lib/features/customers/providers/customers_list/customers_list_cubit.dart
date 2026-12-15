import 'dart:async';

import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customers_list/customers_list_state.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The customers list: search (debounced), role filter, paging, refresh
/// and retry.
class CustomersListCubit extends Cubit<CustomersListState> {
  new(this._repo, {this.debounce = const Duration(milliseconds: 300)})
    : super(const CustomersListState.initial());

  final CustomersRepo _repo;

  /// Wait after the last keystroke before searching.
  final Duration debounce;

  Timer? _debounceTimer;

  /// Only the newest request may change the state: a slow answer to an
  /// older search must not replace a newer one.
  int _request = 0;

  /// Loads the first page for the current query (also "retry").
  Future<void> load() =>
      _firstPage(state.query, state.role, showSkeleton: true);

  /// The role chip changed; null shows every role.
  Future<void> roleChanged(CustomerRole? role) {
    if (role == state.role && state is! CustomersListInitial) {
      return Future.value();
    }
    return _firstPage(state.query, role, showSkeleton: true);
  }

  /// The search text changed. Searches after [debounce].
  void queryChanged(String text) {
    final query = text.trim();
    _debounceTimer?.cancel();
    if (query == state.query) return;
    _debounceTimer = Timer(debounce, () => unawaited(_search(query)));
  }

  /// Clears the search and the role filter at once (the "مسح البحث"
  /// button).
  Future<void> clearSearch() {
    _debounceTimer?.cancel();
    return _firstPage('', null, showSkeleton: true);
  }

  Future<void> _search(String query) =>
      _firstPage(query, state.role, showSkeleton: true);

  /// Pull to refresh: keeps the list on screen until the answer comes.
  Future<void> refresh() => _firstPage(
    state.query,
    state.role,
    showSkeleton: state is! CustomersListSuccess,
  );

  Future<void> _firstPage(
    String query,
    CustomerRole? role, {
    required bool showSkeleton,
  }) async {
    final request = ++_request;
    if (showSkeleton) {
      emit(CustomersListState.loading(query: query, role: role));
    }
    final result = await _repo.list(query: query, role: role);
    if (isClosed || request != _request) return;
    final current = state;
    switch (result) {
      case Success(:final data) when data.items.isEmpty:
        emit(CustomersListState.empty(query: query, role: role));
      case Success(:final data):
        emit(
          CustomersListState.success(
            customers: data.items,
            query: query,
            role: role,
            page: data.pagination.currentPage,
            hasMore: data.pagination.hasMore,
          ),
        );
      case Failure(:final error)
          when current is CustomersListSuccess &&
              current.query == query &&
              current.role == role:
        emit(current.copyWith(staleError: error));
      case Failure(:final error):
        emit(
          CustomersListState.failure(error: error, query: query, role: role),
        );
    }
  }

  /// Loads the next page when the user nears the end of the list.
  Future<void> loadMore() async {
    final current = state;
    if (current is! CustomersListSuccess ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }
    final request = ++_request;
    emit(current.copyWith(loadingMore: true, staleError: null));
    final result = await _repo.list(
      query: current.query,
      role: current.role,
      page: current.page + 1,
    );
    if (isClosed || request != _request) return;
    switch (result) {
      case Success(:final data):
        emit(
          current.copyWith(
            customers: [...current.customers, ...data.items],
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
