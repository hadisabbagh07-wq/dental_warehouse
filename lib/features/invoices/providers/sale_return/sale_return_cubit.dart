import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Returns from one invoice on the server: each tapped line is a
/// `POST /invoices/{id}/items/{item}/return` (no undo), then one
/// `POST /invoices/{id}/reissue` with the settlement. The server computes
/// every amount; nothing is retried on its own.
class SaleReturnCubit extends Cubit<SaleReturnState> {
  new(
    this._reader,
    this._returns,
    this.id, {
    this._refundCurrency = MoneyCurrency.syp,
  }) : super(const SaleReturnState.loading());

  final InvoiceReader _reader;
  final ReturnsRepo _returns;
  final int id;
  final MoneyCurrency _refundCurrency;

  /// Reads the invoice and any return already tapped on it.
  Future<void> load() async {
    emit(const SaleReturnState.loading());
    final invoice = await _reader.invoice(id);
    if (isClosed) return;
    final i = switch (invoice) {
      Success(:final data) => data,
      Failure(:final error) => _fail(error),
    };
    if (i == null) return;
    final returns = await _returns.returnsOf(id);
    if (isClosed) return;
    switch (returns) {
      case Success(:final data):
        emit(
          SaleReturnState.ready(
            invoice: i,
            pending: data.where((r) => r.deferred).firstOrNull,
            settlement: i.customer == null
                ? ReturnSettlement.refund
                : ReturnSettlement.storeCredit,
            refundCurrency: _refundCurrency,
          ),
        );
      case Failure(:final error):
        emit(SaleReturnState.failure(error: error));
    }
  }

  Null _fail(ApiError error) {
    emit(SaleReturnState.failure(error: error));
    return null;
  }

  void setQuantity(int itemId, int quantity) => _update(
    (s) => s.copyWith(quantities: {...s.quantities, itemId: quantity}),
  );

  /// The scanner found a product: its line is shown first. Nothing is
  /// returned until the admin taps "إرجاع" (plan D8). [unitId]: the unit
  /// whose barcode was read, when the product has several.
  void scanned(int productId, String name, {int? unitId}) => _update(
    (s) => s.copyWith(scanned: (id: productId, name: name, unitId: unitId)),
  );

  /// Returns the chosen quantity of the line (saved at once).
  Future<void> returnItem(int itemId) async {
    final s = state;
    if (s is! SaleReturnReady || s.busy) return;
    final item = s.invoice.items.where((i) => i.id == itemId).firstOrNull;
    if (item == null || item.returnableQuantity < 1) return;
    final quantity = s.quantityOf(item).clamp(1, item.returnableQuantity);
    emit(s.copyWith(busyItem: itemId, error: null, failedAction: null));
    // Always the quantity the confirm showed (never the server default).
    final result = await _returns.returnItem(id, itemId, quantity: quantity);
    if (isClosed) return;
    final now = state;
    if (now is! SaleReturnReady) return;
    switch (result) {
      case Success(:final data):
        emit(
          now.copyWith(
            invoice: data.invoice,
            pending: data.returned,
            quantities: {...now.quantities}..remove(itemId),
            busyItem: null,
          ),
        );
      case Failure(:final error):
        emit(
          now.copyWith(
            busyItem: null,
            error: error,
            failedAction: ReturnAction.returnItem,
          ),
        );
    }
  }

  void setSettlement(ReturnSettlement settlement) => _update(
    (s) => settlement == ReturnSettlement.storeCredit && !s.storeCreditAllowed
        ? s
        : s.copyWith(settlement: settlement),
  );

  void setRefundCurrency(MoneyCurrency currency) =>
      _update((s) => s.copyWith(refundCurrency: currency));

  void setRefundMethod(PaymentMethod method) =>
      _update((s) => s.copyWith(refundMethod: method));

  /// Replaces the invoice with a new one holding what is left.
  Future<void> reissue() async {
    final s = state;
    if (s is! SaleReturnReady || !s.canReissue) return;
    emit(s.copyWith(reissuing: true, error: null, failedAction: null));
    // Fully taken off the debt: nothing is left to refund.
    final refund = !s.coveredByDebt && s.settlement == ReturnSettlement.refund;
    final result = await _returns.reissue(
      id,
      ReissueRequest(
        // Covered by the debt: the server needs a value; nothing is left
        // to settle, so store credit (it stays zero).
        settlement: s.coveredByDebt
            ? ReturnSettlement.storeCredit
            : s.settlement,
        refundCurrency: refund ? s.refundCurrency : null,
        refundMethod: refund ? s.refundMethod : null,
      ),
    );
    if (isClosed) return;
    final now = state;
    if (now is! SaleReturnReady) return;
    switch (result) {
      case Success(:final data):
        emit(SaleReturnState.done(invoice: data));
      case Failure(:final error):
        emit(
          now.copyWith(
            reissuing: false,
            error: error,
            failedAction: ReturnAction.reissue,
          ),
        );
    }
  }

  void _update(SaleReturnReady Function(SaleReturnReady) change) {
    if (state case final SaleReturnReady s when !s.busy) emit(change(s));
  }
}
