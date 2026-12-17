import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_state.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Add ([id] null) or edit a customer. Validates locally first (pure
/// business rules), so invalid input never reaches the server. A `403` on
/// edit stays on the form with its error (the screen says the edit is not
/// available for this account).
class CustomerFormCubit extends Cubit<CustomerFormState> {
  new(this._repo, {this.id})
    : super(
        id == null
            ? const CustomerFormState.editing(
                values: CustomerFormValues(),
                initial: CustomerFormValues(),
              )
            : const CustomerFormState.loading(),
      );

  final CustomersRepo _repo;
  final CustomerId? id;

  /// Loads the customer to edit (also "retry"). Does nothing for "add".
  Future<void> load() async {
    final editId = id;
    if (editId == null) return;
    emit(const CustomerFormState.loading());
    final result = await _repo.get(editId);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        final values = CustomerFormValues.fromCustomer(data);
        emit(CustomerFormState.editing(values: values, initial: values));
      case Failure(:final error):
        emit(CustomerFormState.failure(error));
    }
  }

  /// A field changed: store the value and clear that field's errors.
  void edit(String field, CustomerFormValues Function(CustomerFormValues) f) {
    final current = state;
    if (current is! CustomerFormEditing) return;
    final errors = {...current.fieldErrors}..remove(field);
    emit(
      current.copyWith(
        values: f(current.values),
        fieldErrors: errors,
        error: null,
      ),
    );
  }

  Future<void> submit() async {
    final current = state;
    if (current is! CustomerFormEditing || current.submitting) return;
    final v = current.values;

    final draft = CustomerDraft.validate(
      name: v.name,
      priceTier: v.priceTier,
      phone: v.phone,
      shopName: v.shopName,
      address: v.address,
      notes: v.notes,
    );
    final valid = draft.valueOrNull;
    if (draft case Invalid(:final fieldErrors)) {
      emit(current.copyWith(fieldErrors: fieldErrors, error: null));
      return;
    }
    if (valid == null) return;

    emit(
      current.copyWith(submitting: true, fieldErrors: const {}, error: null),
    );
    final editId = id;
    final saved = editId == null
        ? await _repo.create(valid)
        : await _repo.update(editId, valid);
    if (isClosed) return;
    switch (saved) {
      case Success(:final data):
        emit(CustomerFormState.saved(data));
      case Failure(:final error):
        final isFieldError =
            error.type == ApiErrorType.validation &&
            error.fieldErrors.isNotEmpty;
        emit(
          current.copyWith(
            submitting: false,
            fieldErrors: isFieldError ? error.fieldErrors : const {},
            error: isFieldError ? null : error,
          ),
        );
    }
  }
}
