import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';

/// Searches the catalog (name, SKU, barcode) for products to add to the
/// sale. Typing is debounced; only the latest search may answer.
class SaleProductSearchCubit extends Cubit<SaleProductSearchState> {
  new(this._products, {this.debounce = const Duration(milliseconds: 300)})
    : super(const SaleProductSearchState.idle());

  final ProductsReader _products;
  final Duration debounce;
  Timer? _timer;
  int _latest = 0;

  void textChanged(String text) {
    _timer?.cancel();
    final query = text.trim();
    _latest++;
    if (query.isEmpty) {
      emit(const SaleProductSearchState.idle());
      return;
    }
    emit(SaleProductSearchState.searching(query));
    _timer = Timer(debounce, () => unawaited(_search(query, _latest)));
  }

  /// Runs the last search again (after a failure).
  Future<void> retry() async {
    final s = state;
    if (s is SaleSearchFailure) {
      emit(SaleProductSearchState.searching(s.query));
      await _search(s.query, ++_latest);
    }
  }

  void clear() => textChanged('');

  Future<void> _search(String query, int id) async {
    final result = await _products.list(CatalogQueryModel(text: query));
    if (isClosed || id != _latest) return;
    emit(switch (result) {
      Success(:final data) when data.products.isEmpty =>
        SaleProductSearchState.empty(query),
      Success(:final data) => SaleProductSearchState.results(
        query: query,
        products: data.products,
        fromCache: data.cachedAt != null,
      ),
      Failure(:final error) => SaleProductSearchState.failure(query, error),
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
