import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_state.freezed.dart';

@freezed
sealed class CatalogState with _$CatalogState {
  const factory initial() = CatalogInitial;
  const factory loading({required CatalogSearchModel query}) = CatalogLoading;

  /// [cachedAt] is set when the products come from the device cache
  /// (offline). [staleError]: a refresh or next page failed while this
  /// list stayed on screen.
  const factory success({
    required List<ProductModel> products,
    required CatalogSearchModel query,
    required bool hasMore,
    @Default(false) bool loadingMore,
    DateTime? cachedAt,
    ApiError? staleError,

    /// Products of the loaded pages the app could not read and left out.
    @Default(0) int unreadable,
  }) = CatalogSuccess;

  /// Nothing matches [query]. With no text and no filters: the catalog is
  /// empty.
  const factory empty({required CatalogSearchModel query}) = CatalogEmpty;
  const factory failure({
    required ApiError error,
    required CatalogSearchModel query,
  }) = CatalogFailure;

  const new _();

  CatalogSearchModel get query => switch (this) {
    CatalogInitial() => const CatalogSearchModel(),
    CatalogLoading(:final query) ||
    CatalogSuccess(:final query) ||
    CatalogEmpty(:final query) ||
    CatalogFailure(:final query) => query,
  };
}

extension CatalogSuccessX on CatalogSuccess {
  /// The list is the server's, not the copy kept on the device, and the
  /// last call reached the server.
  bool get fromServer => cachedAt == null && !(staleError?.isOffline ?? false);
}
