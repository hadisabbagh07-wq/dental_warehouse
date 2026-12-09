import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_state.freezed.dart';

@freezed
sealed class CatalogState with _$CatalogState {
  const factory initial() = CatalogInitial;
  const factory loading({required CatalogQueryModel query}) = CatalogLoading;

  /// [cachedAt] is set when the products come from the device cache
  /// (offline). [staleError]: a refresh or next page failed while this
  /// list stayed on screen.
  const factory success({
    required List<ProductModel> products,
    required CatalogQueryModel query,
    required bool hasMore,
    @Default(false) bool loadingMore,
    DateTime? cachedAt,
    ApiError? staleError,
  }) = CatalogSuccess;

  /// Nothing matches [query]. With no text and no filters: the catalog is
  /// empty.
  const factory empty({required CatalogQueryModel query}) = CatalogEmpty;
  const factory failure({
    required ApiError error,
    required CatalogQueryModel query,
  }) = CatalogFailure;

  const new _();

  CatalogQueryModel get query => switch (this) {
    CatalogInitial() => const CatalogQueryModel(),
    CatalogLoading(:final query) ||
    CatalogSuccess(:final query) ||
    CatalogEmpty(:final query) ||
    CatalogFailure(:final query) => query,
  };
}
