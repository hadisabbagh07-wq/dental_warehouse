import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_state.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The live result count of the filter sheet ("عرض 24 منتجاً"). Each
/// change of the draft is debounced; only the latest answer is shown.
class FilterCountCubit extends Cubit<FilterCountState> {
  new(this._reader, {this.debounce = const Duration(milliseconds: 250)})
    : super(const FilterCountState.initial());

  final ProductsReader _reader;
  final Duration debounce;
  Timer? _timer;
  int _request = 0;

  int? get _last => switch (state) {
    FilterCountCounted(:final total) => total,
    FilterCountCounting(:final last) => last,
    _ => null,
  };

  /// Counts [draft] (its text included) after the debounce.
  void count(CatalogQueryModel draft) {
    _timer?.cancel();
    final id = ++_request;
    emit(FilterCountState.counting(last: _last));
    _timer = Timer(debounce, () => unawaited(_count(id, draft)));
  }

  Future<void> _count(int id, CatalogQueryModel draft) async {
    final result = await _reader.list(draft.copyWith(page: 1));
    if (isClosed || id != _request) return;
    emit(switch (result) {
      Success(data: final page) when page.total != null =>
        FilterCountState.counted(page.total!),
      _ => const FilterCountState.unavailable(),
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
