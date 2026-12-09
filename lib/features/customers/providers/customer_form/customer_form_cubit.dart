import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_state.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Add ([id] null) or edit a customer. Validates locally first (pure
/// business rules), so invalid input never reaches the server. The credit
/// limit is saved only when [canEditCreditLimit] (the UI shows its fields
/// only then; the server checks again).
class CustomerFormCubit extends Cubit<CustomerFormState> {
  new(this._repo, this._admin, {this.id, this.canEditCreditLimit = false})
    : _savedId = id,
      super(
        id == null
            ? const CustomerFormState.editing(
                values: CustomerFormValues(),
                initial: CustomerFormValues(),
              )
            : const CustomerFormState.loading(),
      );

  final CustomersRepo _repo;
  final CustomerAdminRepo _admin;
  final CustomerId? id;
  final bool canEditCreditLimit;

  /// Set once the customer exists on the server, so a retry after a failed
  /// credit-limit save updates instead of adding a second customer.
  CustomerId? _savedId;
  CreditLimit? _savedLimit;

  /// Loads the customer to edit (also "retry"). Does nothing for "add".
  Future<void> load() async {
    final editId = id;
    if (editId == null) return;
    emit(const CustomerFormState.loading());
    final result = await _repo.get(editId);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        _savedLimit = data.creditLimit;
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
      type: v.type,
      phone: v.phone,
      phone2: v.phone2,
      address: v.address,
      organization: v.organization,
      notes: v.notes,
    );
    final usd = _amount(v.creditUsd, Currency.usd, CreditLimit.usdField);
    final syp = _amount(v.creditSyp, Currency.syp, CreditLimit.sypField);
    final errors = <String, List<String>>{
      if (draft case Invalid(:final fieldErrors)) ...fieldErrors,
      ...usd.errors,
      ...syp.errors,
    };
    final valid = draft.valueOrNull;
    if (errors.isNotEmpty || valid == null) {
      emit(current.copyWith(fieldErrors: errors, error: null));
      return;
    }

    emit(
      current.copyWith(submitting: true, fieldErrors: const {}, error: null),
    );
    final existing = _savedId;
    final saved = existing == null
        ? await _repo.create(valid)
        : await _repo.update(existing, valid);
    if (isClosed) return;
    switch (saved) {
      case Failure(:final error):
        _fail(current, error);
      case Success(:final data):
        _savedId = data.id;
        await _saveLimit(
          current,
          data,
          CreditLimit(usd: usd.money, syp: syp.money),
        );
    }
  }

  Future<void> _saveLimit(
    CustomerFormEditing current,
    CustomerModel customer,
    CreditLimit limit,
  ) async {
    if (!canEditCreditLimit || limit == (_savedLimit ?? const CreditLimit())) {
      emit(CustomerFormState.saved(customer));
      return;
    }
    final result = await _admin.setCreditLimit(customer.id, limit);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        _savedLimit = limit;
        emit(CustomerFormState.saved(data));
      case Failure(:final error):
        _fail(current, error);
    }
  }

  void _fail(CustomerFormEditing current, ApiError error) {
    final isFieldError =
        error.type == ApiErrorType.validation && error.fieldErrors.isNotEmpty;
    emit(
      current.copyWith(
        submitting: false,
        fieldErrors: isFieldError ? error.fieldErrors : const {},
        error: isFieldError ? null : error,
      ),
    );
  }

  static ({Money? money, Map<String, List<String>> errors}) _amount(
    String text,
    Currency currency,
    String field,
  ) => switch (AmountInput.parse(text, currency)) {
    Valid(:final value) => (money: value, errors: const {}),
    Invalid(:final fieldErrors) => (
      money: null,
      errors: {field: fieldErrors[AmountInput.field]!},
    ),
  };
}
