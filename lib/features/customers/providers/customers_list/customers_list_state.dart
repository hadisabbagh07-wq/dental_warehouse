import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customers_list_state.freezed.dart';

/// State of the customers list. [query] is the search text the state
/// belongs to (trimmed) and [type] the type filter, so the UI can tell
/// "no customers yet" from "no results".
@freezed
sealed class CustomersListState with _$CustomersListState {
  const factory initial() = CustomersListInitial;

  /// First page of [query] on its way (skeleton rows).
  const factory loading({@Default('') String query, CustomerType? type}) =
      CustomersListLoading;

  /// [loadingMore]: the next page is on its way. [staleError]: a refresh or
  /// next page failed; the list on screen is kept and a banner says why.
  const factory success({
    required List<CustomerModel> customers,
    required String query,
    required int page,
    required bool hasMore,
    CustomerType? type,
    @Default(false) bool loadingMore,
    ApiError? staleError,
  }) = CustomersListSuccess;

  /// Nothing matches [query]; blank [query] means no customers at all.
  const factory empty({@Default('') String query, CustomerType? type}) =
      CustomersListEmpty;

  const factory failure({
    required ApiError error,
    @Default('') String query,
    CustomerType? type,
  }) = CustomersListFailure;

  const new _();

  String get query => switch (this) {
    CustomersListInitial() => '',
    CustomersListLoading(:final query) ||
    CustomersListSuccess(:final query) ||
    CustomersListEmpty(:final query) ||
    CustomersListFailure(:final query) => query,
  };

  CustomerType? get type => switch (this) {
    CustomersListInitial() => null,
    CustomersListLoading(:final type) ||
    CustomersListSuccess(:final type) ||
    CustomersListEmpty(:final type) ||
    CustomersListFailure(:final type) => type,
  };

  /// True when a search or a type filter narrows the list.
  bool get isFiltered => query.isNotEmpty || type != null;
}
