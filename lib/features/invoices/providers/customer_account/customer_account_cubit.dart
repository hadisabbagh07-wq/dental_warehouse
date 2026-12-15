import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/customer_account/customer_account_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/customer_account/customer_account_state.dart';

/// The account of [customer] as the server has it. Admin only: a worker
/// gets `403` from the server.
class CustomerAccountCubit extends Cubit<CustomerAccountState> {
  new(this._debts, this.customer) : super(const CustomerAccountState.loading());

  final DebtsRepo _debts;
  final CustomerId customer;

  int _request = 0;

  /// First load and "retry": shows the skeleton.
  Future<void> load() async {
    emit(const CustomerAccountState.loading());
    await _fetch();
  }

  /// Pull to refresh (and back from an invoice): keeps the page on screen.
  Future<void> refresh() => state is CustomerAccountSuccess ? _fetch() : load();

  Future<void> _fetch() async {
    final request = ++_request;
    final result = await _debts.account(customer);
    if (isClosed || request != _request) return;
    final current = state;
    emit(switch ((result, current)) {
      (Success(:final data), _) => CustomerAccountState.success(account: data),
      (Failure(:final error), final CustomerAccountSuccess s) => s.copyWith(
        staleError: error,
      ),
      (Failure(:final error), _) => CustomerAccountState.failure(error: error),
    });
  }
}
