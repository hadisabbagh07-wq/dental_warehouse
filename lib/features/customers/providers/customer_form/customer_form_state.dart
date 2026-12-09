import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_form_state.freezed.dart';

/// What the form fields hold, as typed. Validation turns it into a
/// `CustomerDraft` and a `CreditLimit` only on save.
@freezed
abstract class CustomerFormValues with _$CustomerFormValues {
  const factory({
    @Default('') String name,
    CustomerType? type,
    @Default('') String phone,
    @Default('') String phone2,
    @Default('') String address,
    @Default('') String organization,
    @Default('') String notes,
    @Default('') String creditUsd,
    @Default('') String creditSyp,
  }) = _CustomerFormValues;

  const new _();

  factory fromCustomer(CustomerModel c) => CustomerFormValues(
    name: c.name,
    type: c.type,
    phone: c.phone,
    phone2: c.phone2 ?? '',
    address: c.address ?? '',
    organization: c.organization ?? '',
    notes: c.notes ?? '',
    creditUsd: switch (c.creditLimit?.usd) {
      final usd? => AmountInput.format(usd),
      null => '',
    },
    creditSyp: switch (c.creditLimit?.syp) {
      final syp? => AmountInput.format(syp),
      null => '',
    },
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
