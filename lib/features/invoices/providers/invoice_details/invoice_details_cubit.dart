import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One invoice as the server has it (`GET /invoices/{id}`): lines, totals,
/// payment, returns and the invoice it replaced or that replaced it.
class InvoiceDetailsCubit extends Cubit<InvoiceDetailsState> {
  new(this._reader, this.id) : super(const InvoiceDetailsState.loading());

  final InvoiceReader _reader;
  final int id;

  int _request = 0;

  /// First load and "retry": shows the skeleton.
  Future<void> load() async {
    emit(const InvoiceDetailsState.loading());
    await _fetch();
  }

  /// Pull to refresh: keeps the page on screen.
  Future<void> refresh() => state is InvoiceDetailsSuccess ? _fetch() : load();

  Future<void> _fetch() async {
    final request = ++_request;
    final result = await _reader.invoice(id);
    if (isClosed || request != _request) return;
    final current = state;
    switch (result) {
      case Success(:final data):
        emit(InvoiceDetailsState.success(invoice: data));
      case Failure(:final error) when current is InvoiceDetailsSuccess:
        emit(current.copyWith(staleError: error));
      case Failure(:final error):
        emit(InvoiceDetailsState.failure(error: error));
    }
  }
}
