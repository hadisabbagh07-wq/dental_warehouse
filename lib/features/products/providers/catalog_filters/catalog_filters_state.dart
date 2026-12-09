import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_filters_state.freezed.dart';

@freezed
sealed class CatalogFiltersState with _$CatalogFiltersState {
  const factory initial() = CatalogFiltersInitial;
  const factory loading() = CatalogFiltersLoading;
  const factory success(CatalogFiltersModel filters) = CatalogFiltersSuccess;
  const factory failure(ApiError error) = CatalogFiltersFailure;
}
