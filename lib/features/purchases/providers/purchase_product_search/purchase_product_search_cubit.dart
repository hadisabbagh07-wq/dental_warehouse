import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_product_search/purchase_product_search_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/purchases/providers/purchase_product_search/purchase_product_search_state.dart';

/// The type-ahead for products to add to a purchase (`/products/search`:
/// name, product code, barcode). Typing is debounced (300 ms); a newer
/// search makes an older answer be ignored. Offline, the cached catalog
/// answers.
class PurchaseProductSearchCubit extends Cubit<PurchaseProductSearchState> {
  new(this._products, {this.debounce = const Duration(milliseconds: 300)})
    : super(const PurchaseProductSearchState.idle());

  final CatalogReader _products;
  final Duration debounce;
  Timer? _timer;
  int _latest = 0;

  void textChanged(String text) {
    _timer?.cancel();
    final query = text.trim();
    _latest++;
    if (query.isEmpty) {
      emit(const PurchaseProductSearchState.idle());
      return;
    }
    emit(PurchaseProductSearchState.searching(query));
    final id = _latest;
    _timer = Timer(debounce, () => unawaited(_search(query, id)));
  }

  /// Runs the last search again (after a failure).
  Future<void> retry() async {
    final s = state;
    if (s is PurchaseSearchFailure) {
      emit(PurchaseProductSearchState.searching(s.query));
      await _search(s.query, ++_latest);
    }
  }

  void clear() => textChanged('');

  Future<void> _search(String query, int id) async {
    final result = await _products.search(query);
    if (isClosed || id != _latest) return;
    emit(switch (result) {
      Success(:final data) when data.hits.isEmpty =>
        PurchaseProductSearchState.empty(query),
      Success(:final data) => PurchaseProductSearchState.results(
        query: query,
        hits: data.hits,
        fromCache: data.cachedAt != null,
      ),
      Failure(:final error) => PurchaseProductSearchState.failure(query, error),
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
