import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_account_state.freezed.dart';

/// A customer's account (Admin, `GET /customers/{id}/account`): balance
/// figures and open invoices, all as the server computed them.
@freezed
sealed class CustomerAccountState with _$CustomerAccountState {
  const factory loading() = CustomerAccountLoading;

  const factory failure({required ApiError error}) = CustomerAccountFailure;

  /// [staleError]: a refresh failed; the last account stays on screen.
  const factory success({
    required CustomerAccountModel account,
    ApiError? staleError,
  }) = CustomerAccountSuccess;
}
