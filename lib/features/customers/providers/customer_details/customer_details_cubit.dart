import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customer_details/customer_details_state.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One customer's details, and delete (Admin). The server checks the
/// permission again; the UI only offers delete with `deleteCustomer`.
class CustomerDetailsCubit extends Cubit<CustomerDetailsState> {
  new(this._repo, this._admin, this.id)
    : super(const CustomerDetailsState.initial());

  final CustomersRepo _repo;
  final CustomerAdminRepo _admin;
  final CustomerId id;

  /// Loads (or reloads after an edit, or retries) the customer.
  Future<void> load() async {
    if (state is! CustomerDetailsSuccess) {
      emit(const CustomerDetailsState.loading());
    }
    final result = await _repo.get(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => CustomerDetailsState.success(customer: data),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const CustomerDetailsState.notFound(),
      Failure(:final error) => switch (state) {
        final CustomerDetailsSuccess s => s.copyWith(actionError: error),
        _ => CustomerDetailsState.failure(error),
      },
    });
  }

  Future<void> delete() async {
    final current = state;
    if (current is! CustomerDetailsSuccess || current.deleting) return;
    emit(current.copyWith(deleting: true, actionError: null));
    final result = await _admin.delete(id);
    if (isClosed) return;
    emit(switch (result) {
      Success() => const CustomerDetailsState.deleted(),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const CustomerDetailsState.deleted(),
      Failure(:final error) => current.copyWith(actionError: error),
    });
  }
}
