import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_checkout_state.freezed.dart';

/// The finalize sheet: how the sale is paid. The server computes what is
/// paid and what stays as debt; the app only sends what was chosen.
@freezed
abstract class SaleCheckoutState with _$SaleCheckoutState {
  const factory({
    @Default(PaymentMode.full) PaymentMode mode,
    @Default(MoneyCurrency.syp) MoneyCurrency currency,
    @Default(PaymentMethod.cash) PaymentMethod method,

    /// What was typed as paid (partial only).
    @Default('') String paidText,

    /// [paidText] once it parses; null when blank or invalid.
    MoneyValue? paid,

    /// An `AmountError` code for [paidText].
    String? paidError,

    /// When the debt is due (partial or debt), optional.
    DateTime? dueDate,
    @Default(false) bool saving,

    /// The finalized invoice, once the server accepted it.
    InvoiceModel? saved,

    /// The last finalize failed.
    ApiError? error,
  }) = _SaleCheckoutState;

  const new _();

  /// Partial and debt need a customer (`customer_required`).
  bool needsCustomer(InvoiceModel draft) =>
      mode != PaymentMode.full && draft.customer == null;

  /// The receipt prints in the payment currency; a debt sale has no
  /// payment, and debts are kept in USD, so it prints in USD.
  Currency get receiptCurrency =>
      mode == PaymentMode.debt ? Currency.usd : currency.currency;

  bool get paidMissing =>
      mode == PaymentMode.partial &&
      (paid == null || paid!.isZero || paid!.isNegative);

  bool canSave(InvoiceModel draft) =>
      !saving &&
      saved == null &&
      draft.items.isNotEmpty &&
      !needsCustomer(draft) &&
      !paidMissing;
}
