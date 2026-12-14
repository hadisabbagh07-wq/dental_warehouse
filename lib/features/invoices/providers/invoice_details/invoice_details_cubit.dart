import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One invoice as the server has it (`GET /invoices/{id}`): lines, totals,
/// payment, returns and the invoice it replaced or that replaced it.
class InvoiceDetailsCubit extends Cubit<InvoiceDetailsState> {
  new(this._reader, this._returns, this.id)
    : super(const InvoiceDetailsState.loading());

  final InvoiceReader _reader;
  final ReturnsRepo _returns;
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
        final (:settled, :pending) = await _returnsOf(data);
        if (isClosed || request != _request) return;
        emit(
          InvoiceDetailsState.success(
            invoice: data,
            returns: settled,
            pending: pending,
          ),
        );
      case Failure(:final error) when current is InvoiceDetailsSuccess:
        emit(current.copyWith(staleError: error));
      case Failure(:final error):
        emit(InvoiceDetailsState.failure(error: error));
    }
  }

  /// The settlement behind a reissue: a replaced invoice's own returns, or
  /// the returns of the invoice this one replaces that led to it. And on a
  /// final invoice with returned items, the return still waiting for its
  /// reissue. Not critical: a failed read shows the invoice without them.
  Future<({List<ReturnModel> settled, ReturnModel? pending})> _returnsOf(
    InvoiceModel invoice,
  ) async {
    const none = (settled: <ReturnModel>[], pending: null);
    final replaced = invoice.status == InvoiceStatus.replaced;
    final tapped =
        invoice.status == InvoiceStatus.finalized &&
        invoice.items.any((i) => i.returnedQuantity > 0);
    final source = replaced || tapped
        ? invoice.id
        : switch (invoice.reissue) {
            InvoiceReissueModel(
              reason: ReissueReason.returned,
              :final replaces?,
            ) =>
              replaces.id,
            _ => null,
          };
    if (source == null) return none;
    return switch (await _returns.returnsOf(source)) {
      Success(:final data) => (
        settled: [
          for (final r in data)
            if (!r.deferred &&
                (source == invoice.id || r.reissuedInvoiceId == invoice.id))
              r,
        ],
        pending: tapped ? data.where((r) => r.deferred).firstOrNull : null,
      ),
      Failure() => none,
    };
  }
}
