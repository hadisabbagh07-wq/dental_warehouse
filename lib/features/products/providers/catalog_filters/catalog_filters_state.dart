import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_options_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_filters_state.freezed.dart';

/// The category tree and manufacturers for the chips row and the sheet.
@freezed
sealed class CatalogFiltersState with _$CatalogFiltersState {
  const factory initial() = CatalogFiltersInitial;
  const factory loading() = CatalogFiltersLoading;
  const factory success(CatalogOptionsModel options) = CatalogFiltersSuccess;
  const factory failure(ApiError error) = CatalogFiltersFailure;
}
