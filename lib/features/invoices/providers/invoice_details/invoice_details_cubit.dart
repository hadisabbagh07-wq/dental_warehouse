import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One saved invoice: its lines with what came back, totals, what it
/// still owes and its returns. Reloaded after a return or a correction.
class InvoiceDetailsCubit extends Cubit<InvoiceDetailsState> {
  new(this._reader, this.id) : super(const InvoiceDetailsState.loading());

  final InvoiceReader _reader;
  final SaleInvoiceId id;

  int _request = 0;

  /// First load and "retry": shows the skeleton.
  Future<void> load() async {
    emit(const InvoiceDetailsState.loading());
    await _fetch();
  }

  /// After a return or a correction: keeps the page on screen.
  Future<void> refresh() => state is InvoiceDetailsSuccess ? _fetch() : load();

  Future<void> _fetch() async {
    final request = ++_request;
    final result = await _reader.details(id);
    if (isClosed || request != _request) return;
    final current = state;
    switch (result) {
      case Success(:final data):
        emit(InvoiceDetailsState.success(details: data));
      case Failure(:final error) when current is InvoiceDetailsSuccess:
        emit(current.copyWith(staleError: error));
      case Failure(:final error):
        emit(InvoiceDetailsState.failure(error: error));
    }
  }
}
