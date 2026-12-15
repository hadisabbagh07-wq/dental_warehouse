import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_options_model.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_state.dart';

/// The category tree and the manufacturers for the chips row and the
/// filter sheet.
class CatalogFiltersCubit extends Cubit<CatalogFiltersState> {
  new(this._reader) : super(const CatalogFiltersState.initial());

  final CatalogReader _reader;

  Future<void> load() async {
    if (state is CatalogFiltersSuccess) return;
    emit(const CatalogFiltersState.loading());
    final result = await _reader.categories();
    final manufacturers = await _reader.manufacturers();
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => CatalogFiltersState.success(
        CatalogOptionsModel(categories: data, manufacturers: manufacturers),
      ),
      Failure(:final error) => CatalogFiltersState.failure(error),
    });
  }

  /// The manufacturers come from the products seen so far: read them
  /// again before the filter sheet opens.
  Future<void> refreshManufacturers() async {
    final shown = state;
    if (shown is! CatalogFiltersSuccess) return;
    final names = await _reader.manufacturers();
    if (isClosed) return;
    emit(CatalogFiltersState.success(shown.options.withManufacturers(names)));
  }
}
