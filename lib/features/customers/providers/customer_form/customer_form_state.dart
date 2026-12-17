import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_form_state.freezed.dart';

/// What the form fields hold, as typed. Validation turns it into a
/// `CustomerDraft` only on save.
@freezed
abstract class CustomerFormValues with _$CustomerFormValues {
  const factory({
    @Default('') String name,
    PriceTier? priceTier,
    @Default('') String phone,
    @Default('') String shopName,
    @Default('') String address,
    @Default('') String notes,
  }) = _CustomerFormValues;

  const new _();

  factory fromCustomer(CustomerModel c) => CustomerFormValues(
    name: c.name,
    priceTier: c.priceTier,
    phone: c.phone,
    shopName: c.shopName ?? '',
    address: c.address ?? '',
    notes: c.notes ?? '',
  );
}

/// State of the add / edit customer form.
@freezed
sealed class CustomerFormState with _$CustomerFormState {
  /// Editing: the customer is being loaded.
  const factory loading() = CustomerFormLoading;

  /// Editing: the customer could not be loaded.
  const factory failure(ApiError error) = CustomerFormFailure;

  /// The form. [initial] is what was loaded, to detect unsaved changes.
  /// [fieldErrors]: field to local error codes or server messages.
  /// [error]: a save failure that belongs to no field.
  const factory editing({
    required CustomerFormValues values,
    required CustomerFormValues initial,
    @Default(<String, List<String>>{}) Map<String, List<String>> fieldErrors,
    @Default(false) bool submitting,
    ApiError? error,
  }) = CustomerFormEditing;

  /// Saved; the page closes and hands [customer] back.
  const factory saved(CustomerModel customer) = CustomerFormSaved;

  const new _();

  /// True when leaving would lose typed changes.
  bool get isDirty => switch (this) {
    CustomerFormEditing(:final values, :final initial) => values != initial,
    _ => false,
  };
}
