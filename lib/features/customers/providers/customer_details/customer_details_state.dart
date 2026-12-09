import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_details_state.freezed.dart';

/// State of the customer details page.
@freezed
sealed class CustomerDetailsState with _$CustomerDetailsState {
  const factory initial() = CustomerDetailsInitial;

  const factory loading() = CustomerDetailsLoading;

  /// [deleting]: a delete is on its way. [actionError]: the last delete
  /// failed; the details stay on screen.
  const factory success({
    required CustomerModel customer,
    @Default(false) bool deleting,
    ApiError? actionError,
  }) = CustomerDetailsSuccess;

  /// The customer does not exist (deleted elsewhere, or a bad link).
  const factory notFound() = CustomerDetailsNotFound;

  const factory failure(ApiError error) = CustomerDetailsFailure;

  /// Deleted; the page closes.
  const factory deleted() = CustomerDetailsDeleted;
}
