import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'debt_payment_state.freezed.dart';

/// "تسديد دين" on one invoice: the amount, currency and method of one
/// payment (`POST /invoices/{id}/payments`). The server checks the amount
/// against what is left and computes the new remaining.
@freezed
sealed class DebtPaymentState with _$DebtPaymentState {
  const factory loading() = DebtPaymentLoading;

  /// The invoice could not be read.
  const factory failure({required ApiError error}) = DebtPaymentFailure;

  const factory ready({
    required InvoiceModel invoice,
    @Default(MoneyCurrency.syp) MoneyCurrency currency,
    @Default(PaymentMethod.cash) PaymentMethod method,

    /// What was typed.
    @Default('') String amountText,

    /// `amountText` once it parses; null when blank or invalid.
    MoneyValue? amount,

    /// "كامل المتبقي" was picked: `amount` is the server's remaining in
    /// `currency`, exactly as sent.
    @Default(false) bool full,

    /// An `AmountError` code for `amountText`.
    String? amountError,
    @Default(false) bool saving,

    /// The last payment failed (never retried automatically).
    ApiError? error,
  }) = DebtPaymentReady;

  /// The server recorded [payment]; [invoice] is the invoice read again
  /// after it (null when that read failed), [customerName] who paid.
  const factory done({
    required PaymentModel payment,
    InvoiceModel? invoice,
    String? customerName,
  }) = DebtPaymentDone;
}

extension DebtPaymentReadyX on DebtPaymentReady {
  /// What is left on the invoice in the chosen currency (server value).
  MoneyValue get remaining => invoice.payment.due.inCurrency(currency.currency);

  bool get canPay =>
      !saving &&
      amountError == null &&
      switch (amount) {
        final a? => !a.isZero && !a.isNegative,
        null => false,
      };
}
