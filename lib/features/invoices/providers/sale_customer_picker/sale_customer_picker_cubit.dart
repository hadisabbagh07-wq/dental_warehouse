import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_customer_picker/sale_customer_picker_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_customer_picker/sale_customer_picker_state.dart';

/// The customer picker of the payment sheet: the first page of customers,
/// then a debounced search by name, phone or clinic. Only the latest
/// search may answer.
class SaleCustomerPickerCubit extends Cubit<SaleCustomerPickerState> {
  new(this._customers, {this.debounce = const Duration(milliseconds: 300)})
    : super(const SaleCustomerPickerState.loading(''));

  final CustomersRepo _customers;
  final Duration debounce;
  Timer? _timer;
  int _latest = 0;

  /// Loads the first page (no query).
  Future<void> start() => _search('', ++_latest);

  void textChanged(String text) {
    _timer?.cancel();
    final query = text.trim();
    final id = ++_latest;
    emit(SaleCustomerPickerState.loading(query));
    _timer = Timer(debounce, () => unawaited(_search(query, id)));
  }

  /// Runs the last search again (after a failure).
  Future<void> retry() async {
    final query = switch (state) {
      SaleCustomerPickerFailure(:final query) => query,
      _ => null,
    };
    if (query == null) return;
    emit(SaleCustomerPickerState.loading(query));
    await _search(query, ++_latest);
  }

  Future<void> _search(String query, int id) async {
    final result = await _customers.list(query: query);
    if (isClosed || id != _latest) return;
    emit(switch (result) {
      Success(:final data) when data.customers.isEmpty =>
        SaleCustomerPickerState.empty(query),
      Success(:final data) => SaleCustomerPickerState.results(
        query: query,
        customers: data.customers,
      ),
      Failure(:final error) => SaleCustomerPickerState.failure(query, error),
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
