import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_state.dart';

/// Changes the payment status of final invoice [id] (admin). The server
/// records or voids the payments and sends the invoice back; a failed
/// change is never retried automatically (no Idempotency-Key yet).
class PaymentStatusCubit extends Cubit<PaymentStatusState> {
  new(
    this._reader,
    this._status,
    this.id, {
    this.startCurrency = MoneyCurrency.syp,
  }) : super(const PaymentStatusState.loading());

  final InvoiceReader _reader;
  final PaymentStatusRepo _status;
  final int id;

  /// The payment currency the form starts with.
  final MoneyCurrency startCurrency;

  /// Starts on "مدفوعة" when something is due, else on "دين".
  Future<void> load() async {
    emit(const PaymentStatusState.loading());
    final result = await _reader.invoice(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => PaymentStatusState.ready(
        invoice: data,
        change: data.payment.due.usd.isZero
            ? PaymentStatusChange.unpaid
            : PaymentStatusChange.paid,
        currency: startCurrency,
      ),
      Failure(:final error) => PaymentStatusState.failure(error: error),
    });
  }

  void _edit(PaymentStatusReady Function(PaymentStatusReady s) change) {
    if (state case final PaymentStatusReady s when !s.saving) {
      emit(change(s).copyWith(error: null));
    }
  }

  void choose(PaymentStatusChange change) =>
      _edit((s) => s.copyWith(change: change));

  void setCurrency(MoneyCurrency currency) =>
      _edit((s) => s.copyWith(currency: currency));

  void setMethod(PaymentMethod method) =>
      _edit((s) => s.copyWith(method: method));

  void setNote(String note) => _edit((s) => s.copyWith(note: note));

  void setReason(String reason) => _edit((s) => s.copyWith(reason: reason));

  /// Sends the change once. Ignored while one runs or when there is
  /// nothing to change.
  Future<void> save() async {
    final s = state;
    if (s is! PaymentStatusReady || !s.canSave) return;
    emit(s.copyWith(saving: true, error: null));
    String? text(String v) => v.trim().isEmpty ? null : v.trim();
    final request = switch (s.change) {
      PaymentStatusChange.paid => PaymentStatusRequest.paid(
        currency: s.currency,
        method: s.method,
        note: text(s.note),
      ),
      PaymentStatusChange.unpaid => PaymentStatusRequest.unpaid(
        reason: text(s.reason),
      ),
    };
    final result = await _status.changePaymentStatus(id, request);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => PaymentStatusState.done(invoice: data),
      Failure(:final error) => s.copyWith(saving: false, error: error),
    });
  }
}
