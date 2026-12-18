import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'payment_status_state.freezed.dart';

/// Payment status of one final invoice (admin):
/// `PATCH /invoices/{id}/payment-status`. "مدفوعة" pays everything still
/// due in one payment; "دين" voids this invoice's payments. Every amount
/// shown is the server's.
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

    /// "مدفوعة": an optional note.
    @Default('') String note,

    /// "دين": an optional reason.
    @Default('') String reason,
    @Default(false) bool saving,

    /// The last change failed (never retried automatically).
    ApiError? error,
  }) = PaymentStatusReady;

  /// The server changed it; [invoice] is the invoice it sent back.
  const factory done({required InvoiceModel invoice}) = PaymentStatusDone;
}

extension PaymentStatusReadyX on PaymentStatusReady {
  /// What "مدفوعة" records: everything still due, in the chosen currency.
  MoneyValue get due => invoice.payment.due.inCurrency(currency.currency);

  /// What "دين" voids: what was paid, in the chosen currency.
  MoneyValue get paid => invoice.payment.paid.inCurrency(currency.currency);

  /// "مدفوعة" needs something due; "دين" needs a payment to void.
  bool get canPay => !invoice.payment.due.usd.isZero;
  bool get canUnpay => !invoice.payment.paid.usd.isZero;

  bool get canSave =>
      !saving &&
      switch (change) {
        PaymentStatusChange.paid => canPay,
        PaymentStatusChange.unpaid => canUnpay,
      };
}
