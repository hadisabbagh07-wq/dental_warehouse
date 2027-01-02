import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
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
  /// chosen subcategory is dropped.
  Future<void> selectCategory(int? mainId) => _search(
    state.query.copyWith(mainCategoryId: mainId, subcategoryId: null, page: 1),
  );

  /// The second chips row: one subcategory of the chosen main category, or
  /// all of them with null ("الكل").
  Future<void> selectSubcategory(int? id) =>
      _search(state.query.copyWith(subcategoryId: id, page: 1));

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
    final result = await _nextVisible(query, id);
    if (result == null) return;
    switch (result) {
      case Success(:final data) when data.items.isEmpty:
        emit(CatalogState.empty(query: query));
      case Success(:final data):
        emit(_success(data, query));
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
    final result = await _nextVisible(query, id);
    if (result == null) return;
    switch (result) {
      case Success(:final data):
        emit(
          shown.copyWith(
            products: [...shown.products, ...data.items],
            query: query.copyWith(page: data.pagination.currentPage),
            unreadable: shown.unreadable + data.unreadable,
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
    final result = await _nextVisible(query, id);
    if (result == null) return;
    emit(switch (result) {
      Success(:final data) when data.items.isEmpty => CatalogState.empty(
        query: query,
      ),
      Success(:final data) => _success(data, query),
      Failure(:final error) => CatalogState.failure(error: error, query: query),
    });
  }

  static CatalogState _success(
    ProductsPageModel data,
    CatalogSearchModel query,
  ) => CatalogState.success(
    products: data.items,
    query: query.copyWith(page: data.pagination.currentPage),
    hasMore: data.hasMore,
    cachedAt: data.cachedAt,
    unreadable: data.unreadable,
  );

  /// [query]'s page, or the first page after it that has a product to
  /// show: a page can hold only inactive products, which are hidden, while
  /// more pages follow. Null when request [id] is no longer the latest.
  Future<ApiResult<ProductsPageModel>?> _nextVisible(
    CatalogSearchModel query,
    int id,
  ) async {
    var page = query;
    var unreadable = 0;
    while (true) {
      final result = await _reader.products(page.toRequest());
      if (isClosed || id != _request) return null;
      switch (result) {
        case Success(:final data) when data.items.isEmpty && data.hasMore:
          unreadable += data.unreadable;
          page = page.copyWith(page: page.page + 1);
        case Success(:final data):
          return Success(
            ProductsPageModel(
              items: data.items,
              pagination: data.pagination,
              cachedAt: data.cachedAt,
              unreadable: unreadable + data.unreadable,
            ),
          );
        case Failure():
          return result;
      }
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
