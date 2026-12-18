import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'payment_status_state.freezed.dart';

/// "حالة الدفع" on one final invoice (admin): mark it "مدفوعة" (one
/// payment for everything still due, in a currency and with a method) or
/// "دين" (its payments are voided). `PATCH /invoices/{id}/payment-status`;
/// the server computes every amount.
@freezed
sealed class PaymentStatusState with _$PaymentStatusState {
  const factory loading() = PaymentStatusLoading;

  /// The invoice could not be read.
  const factory failure({required ApiError error}) = PaymentStatusFailure;

  const factory ready({
    required InvoiceModel invoice,
    required PaymentStatusChange change,
    @Default(MoneyCurrency.syp) MoneyCurrency currency,
    @Default(PaymentMethod.cash) PaymentMethod method,

    /// Optional note on the payment ("مدفوعة").
    @Default('') String note,

    /// Optional reason ("دين").
    @Default('') String reason,
    @Default(false) bool saving,

    /// The last change failed (never retried automatically).
    ApiError? error,
  }) = PaymentStatusReady;

  /// The server changed the status; [invoice] is its answer.
  const factory done({required InvoiceModel invoice}) = PaymentStatusDone;
}

/// Which changes an invoice allows: "مدفوعة" while something is due, "دين"
/// once something is paid and only with a customer (nobody can be asked to
/// pay a walk-in debt, and a final invoice cannot get a customer). Final
/// invoices only.
extension PaymentStatusChangesX on InvoiceModel {
  bool get canMarkPaid =>
      status == InvoiceStatus.finalized && !payment.due.usd.isZero;

  bool get canMarkUnpaid => _paidFinal && customer != null;

  /// "دين" would apply, but the invoice has no customer: the form shows it
  /// disabled with the reason.
  bool get debtNeedsCustomer => _paidFinal && customer == null;

  bool get _paidFinal =>
      status == InvoiceStatus.finalized && !payment.paid.usd.isZero;

  List<PaymentStatusChange> get paymentStatusChanges => [
    if (canMarkPaid) PaymentStatusChange.paid,
    if (canMarkUnpaid) PaymentStatusChange.unpaid,
  ];
}

extension PaymentStatusReadyX on PaymentStatusReady {
  /// What "مدفوعة" records: the server's remaining in the chosen currency,
  /// exactly as sent.
  MoneyValue get dueAmount => invoice.payment.due.inCurrency(currency.currency);

  /// What "دين" voids: the server's paid amount in [currency].
  MoneyValue get paidAmount =>
      invoice.payment.paid.inCurrency(currency.currency);

  bool get canSubmit =>
      !saving && invoice.paymentStatusChanges.contains(change);
}
