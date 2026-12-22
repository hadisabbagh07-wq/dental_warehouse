import 'dart:async';

import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';

/// The type-ahead for products to add to the sale (`/products/search`:
/// name, product code, barcode). Typing is debounced (300 ms); a newer
/// search makes an older answer be ignored. Offline, the cached catalog
/// answers.
class SaleProductSearchCubit extends Cubit<SaleProductSearchState> {
  new(this._products, {this.debounce = const Duration(milliseconds: 300)})
    : super(const SaleProductSearchState.idle());

  final CatalogReader _products;
  final Duration debounce;
  Timer? _timer;
  int _latest = 0;
  PriceTier _tier = PriceTier.first;

  /// [tier]: the price a new line will start on (`InvoiceModel.newLineTier`).
  void textChanged(String text, {PriceTier tier = PriceTier.first}) {
    _tier = tier;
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
    final result = await _products.search(query, tier: _tier);
    if (isClosed || id != _latest) return;
    emit(switch (result) {
      Success(:final data) when data.hits.isEmpty =>
        SaleProductSearchState.empty(query),
      Success(:final data) => SaleProductSearchState.results(
        query: query,
        hits: data.hits,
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
