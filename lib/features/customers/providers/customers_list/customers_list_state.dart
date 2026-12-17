import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customers_list_state.freezed.dart';

/// State of the customers list. [query] is the search text the state
/// belongs to (trimmed) and [priceTier] the price tier filter, so the UI
/// can tell "no customers yet" from "no results".
@freezed
sealed class CustomersListState with _$CustomersListState {
  const factory initial() = CustomersListInitial;

  /// First page of [query] on its way (skeleton rows).
  const factory loading({@Default('') String query, PriceTier? priceTier}) =
      CustomersListLoading;

  /// [loadingMore]: the next page is on its way. [staleError]: a refresh or
  /// next page failed; the list on screen is kept and a banner says why.
  const factory success({
    required List<CustomerModel> customers,
    required String query,
    required int page,
    required bool hasMore,
    PriceTier? priceTier,
    @Default(false) bool loadingMore,
    ApiError? staleError,
  }) = CustomersListSuccess;

  /// Nothing matches [query]; blank [query] means no customers at all.
  const factory empty({@Default('') String query, PriceTier? priceTier}) =
      CustomersListEmpty;

  const factory failure({
    required ApiError error,
    @Default('') String query,
    PriceTier? priceTier,
  }) = CustomersListFailure;

  const new _();

  String get query => switch (this) {
    CustomersListInitial() => '',
    CustomersListLoading(:final query) ||
    CustomersListSuccess(:final query) ||
    CustomersListEmpty(:final query) ||
    CustomersListFailure(:final query) => query,
  };

  PriceTier? get priceTier => switch (this) {
    CustomersListInitial() => null,
    CustomersListLoading(:final priceTier) ||
    CustomersListSuccess(:final priceTier) ||
    CustomersListEmpty(:final priceTier) ||
    CustomersListFailure(:final priceTier) => priceTier,
  };

  /// True when a search or a price tier filter narrows the list.
  bool get isFiltered => query.isNotEmpty || priceTier != null;
}
