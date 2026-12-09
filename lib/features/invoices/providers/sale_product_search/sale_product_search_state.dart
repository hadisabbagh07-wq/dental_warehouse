import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_product_search_state.freezed.dart';

/// Products to add to the sale, for the text typed in its search box.
@freezed
sealed class SaleProductSearchState with _$SaleProductSearchState {
  /// Nothing typed: the screen shows the sale's lines.
  const factory idle() = SaleSearchIdle;

  const factory searching(String query) = SaleSearchSearching;

  const factory results({
    required String query,
    required List<ProductModel> products,

    /// Served from the device because the network failed.
    @Default(false) bool fromCache,
  }) = SaleSearchResults;

  const factory empty(String query) = SaleSearchEmpty;

  const factory failure(String query, ApiError error) = SaleSearchFailure;
}
