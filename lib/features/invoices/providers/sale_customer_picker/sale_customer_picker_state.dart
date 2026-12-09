import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_customer_picker_state.freezed.dart';

/// Customers to put on the sale, for the text typed in the picker.
@freezed
sealed class SaleCustomerPickerState with _$SaleCustomerPickerState {
  const factory loading(String query) = SaleCustomerPickerLoading;

  const factory results({
    required String query,
    required List<CustomerModel> customers,
  }) = SaleCustomerPickerResults;

  const factory empty(String query) = SaleCustomerPickerEmpty;

  const factory failure(String query, ApiError error) =
      SaleCustomerPickerFailure;
}
