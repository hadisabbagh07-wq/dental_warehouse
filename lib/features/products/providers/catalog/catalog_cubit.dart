import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:dental_warehouse/features/products/providers/catalog/catalog_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/catalog/catalog_state.dart';

/// The catalog list: search text (debounced), category chips, filter
/// sheet, paging and refresh. Only the latest request may change the
/// state, so a slow old search never overwrites a newer one.
class CatalogCubit extends Cubit<CatalogState> {
  new(this._reader, {this.debounce = const Duration(milliseconds: 300)})
    : super(const CatalogState.initial());

  final CatalogReader _reader;
  final Duration debounce;
  Timer? _timer;
  int _request = 0;

  Future<void> load() => _search(state.query.copyWith(page: 1));

  /// Search text, applied [debounce] after the last change.
  void textChanged(String text) {
    _timer?.cancel();
    final trimmed = text.trim();
    if (trimmed == state.query.text) return;
    _timer = Timer(
      debounce,
      () => unawaited(_search(state.query.copyWith(text: trimmed, page: 1))),
    );
  }

  /// The chips row: one main category, or all with null ("الكل"). A
  /// subcategory chosen in the sheet is dropped.
  Future<void> selectCategory(int? mainId) => _search(
    state.query.copyWith(mainCategoryId: mainId, subcategoryId: null, page: 1),
  );

  /// The filter sheet's result: its filters replace the current ones; the
  /// search text stays.
  Future<void> applyFilters(CatalogSearchModel filters) =>
      _search(filters.copyWith(text: state.query.text, page: 1));

  Future<void> clearFilters() =>
      _search(state.query.withoutFilters().copyWith(page: 1));

  /// "No results" → start over: no text, no filters.
  Future<void> clearAll() => _search(const CatalogSearchModel());

  /// Pull to refresh: keeps the list on screen; a failure shows a banner.
  Future<void> refresh() async {
    final shown = state;
    if (shown is! CatalogSuccess) return await load();
    final id = ++_request;
    final query = shown.query.copyWith(page: 1);
    final result = await _reader.products(query.toRequest());
    if (isClosed || id != _request) return;
    switch (result) {
      case Success(:final data) when data.items.isEmpty:
        emit(CatalogState.empty(query: query));
      case Success(:final data):
        emit(
          CatalogState.success(
            products: data.items,
            query: query,
            hasMore: data.hasMore,
            cachedAt: data.cachedAt,
          ),
        );
      case Failure(:final error):
        emit(shown.copyWith(staleError: error));
    }
  }

  Future<void> loadMore() async {
    final shown = state;
    if (shown is! CatalogSuccess || !shown.hasMore || shown.loadingMore) {
      return;
    }
    final id = ++_request;
    emit(shown.copyWith(loadingMore: true, staleError: null));
    final query = shown.query.copyWith(page: shown.query.page + 1);
    final result = await _reader.products(query.toRequest());
    if (isClosed || id != _request) return;
    switch (result) {
      case Success(:final data):
        emit(
          shown.copyWith(
            products: [...shown.products, ...data.items],
            query: query,
            hasMore: data.hasMore,
            loadingMore: false,
            staleError: null,
            cachedAt: data.cachedAt ?? shown.cachedAt,
          ),
        );
      case Failure(:final error):
        emit(shown.copyWith(loadingMore: false, staleError: error));
    }
  }

  Future<void> _search(CatalogSearchModel query) async {
    _timer?.cancel();
    final id = ++_request;
    emit(CatalogState.loading(query: query));
    final result = await _reader.products(query.toRequest());
    if (isClosed || id != _request) return;
    emit(switch (result) {
      Success(:final data) when data.items.isEmpty => CatalogState.empty(
        query: query,
      ),
      Success(:final data) => CatalogState.success(
        products: data.items,
        query: query,
        hasMore: data.hasMore,
        cachedAt: data.cachedAt,
      ),
      Failure(:final error) => CatalogState.failure(error: error, query: query),
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
