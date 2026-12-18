import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_state.dart';

/// "حالة الدفع" on invoice [id] (admin, final invoices). The change is
/// sent once: a failure is never retried automatically (no
/// Idempotency-Key yet).
class PaymentStatusCubit extends Cubit<PaymentStatusState> {
  new(
    this._reader,
    this._debts,
    this.id, {
    this.startCurrency = MoneyCurrency.syp,
  }) : super(const PaymentStatusState.loading());

  final InvoiceReader _reader;
  final DebtsRepo _debts;
  final int id;

  /// The currency the form starts with (the app's display currency).
  final MoneyCurrency startCurrency;

  /// Reads the invoice. The form starts on "دين" only when that is the one
  /// change allowed, else on "مدفوعة".
  Future<void> load() async {
    emit(const PaymentStatusState.loading());
    final result = await _reader.invoice(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => PaymentStatusState.ready(
        invoice: data,
        change: !data.canMarkPaid && data.canMarkUnpaid
            ? PaymentStatusChange.unpaid
            : PaymentStatusChange.paid,
        currency: startCurrency,
      ),
      Failure(:final error) => PaymentStatusState.failure(error: error),
    });
  }

  /// A new change starts with an empty note and reason (their fields are
  /// rebuilt empty).
  void setChange(PaymentStatusChange change) => _edit(
    (s) => s.change == change
        ? s
        : s.copyWith(change: change, note: '', reason: ''),
  );

  void setCurrency(MoneyCurrency currency) =>
      _edit((s) => s.copyWith(currency: currency));

  void setMethod(PaymentMethod method) =>
      _edit((s) => s.copyWith(method: method));

  void setNote(String note) => _edit((s) => s.copyWith(note: note));

  void setReason(String reason) => _edit((s) => s.copyWith(reason: reason));

  void _edit(PaymentStatusReady Function(PaymentStatusReady s) change) {
    if (state case final PaymentStatusReady s when !s.saving) {
      emit(change(s).copyWith(error: null));
    }
  }

  /// Sends the change once. Ignored while one runs or when the invoice
  /// does not allow it.
  Future<void> submit() async {
    final s = state;
    if (s is! PaymentStatusReady || !s.canSubmit) return;
    emit(s.copyWith(saving: true, error: null));
    final note = s.note.trim();
    final reason = s.reason.trim();
    final request = switch (s.change) {
      PaymentStatusChange.paid => PaymentStatusRequest.paid(
        currency: s.currency,
        method: s.method,
        note: note.isEmpty ? null : note,
      ),
      PaymentStatusChange.unpaid => PaymentStatusRequest.unpaid(
        reason: reason.isEmpty ? null : reason,
      ),
    };
    final result = await _debts.changePaymentStatus(id, request);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => PaymentStatusState.done(invoice: data),
      Failure(:final error) => s.copyWith(saving: false, error: error),
    });
  }
}
