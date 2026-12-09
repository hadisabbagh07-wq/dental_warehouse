import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_state.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_state.dart';

/// Categories and brands for the chips row and the filter sheet.
class CatalogFiltersCubit extends Cubit<CatalogFiltersState> {
  new(this._repo) : super(const CatalogFiltersState.initial());

  final CatalogFiltersRepo _repo;

  Future<void> load() async {
    if (state is CatalogFiltersSuccess) return;
    emit(const CatalogFiltersState.loading());
    final result = await _repo.filters();
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => CatalogFiltersState.success(data),
      Failure(:final error) => CatalogFiltersState.failure(error),
    });
  }
}
