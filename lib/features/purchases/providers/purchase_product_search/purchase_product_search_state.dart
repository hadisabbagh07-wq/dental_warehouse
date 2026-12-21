import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'purchase_product_search_state.freezed.dart';

/// Products to add to a purchase, for the text typed in its search box.
@freezed
sealed class PurchaseProductSearchState with _$PurchaseProductSearchState {
  /// Nothing typed.
  const factory idle() = PurchaseSearchIdle;

  const factory searching(String query) = PurchaseSearchSearching;

  const factory results({
    required String query,
    required List<ProductHit> hits,

    /// Served from the device because the network failed.
    @Default(false) bool fromCache,
  }) = PurchaseSearchResults;

  const factory empty(String query) = PurchaseSearchEmpty;

  const factory failure(String query, ApiError error) = PurchaseSearchFailure;
}
