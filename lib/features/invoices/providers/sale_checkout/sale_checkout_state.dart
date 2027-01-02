import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_checkout_state.freezed.dart';

/// What prints once the sale is saved (Saleh, 2027-01-02).
enum PrintChoice {
  /// "بيع في المستودع".
  warehouse(1),

  /// "توصيل": one copy goes with the goods, one stays.
  delivery(2),

  /// "حفظ فقط": the receipt opens and prints only when asked.
  saveOnly(0);

  new(this.copies);

  final int copies;
}

/// The finalize sheet: how the sale is paid. The server computes what is
/// paid and what stays as debt; the app only sends what was chosen.
@freezed
abstract class SaleCheckoutState with _$SaleCheckoutState {
  const factory({
    @Default(PaymentMode.full) PaymentMode mode,
    @Default(MoneyCurrency.syp) MoneyCurrency currency,
    @Default(PaymentMethod.cash) PaymentMethod method,

    /// When the debt is due (debt only), optional.
    DateTime? dueDate,
    @Default(false) bool saving,

    @Default(PrintChoice.warehouse) PrintChoice printChoice,

    /// The finalized invoice, once the server accepted it.
    InvoiceModel? saved,

    /// The last finalize failed.
    ApiError? error,
  }) = _SaleCheckoutState;

  const new _();

  /// A debt needs a customer (`customer_required`).
  bool needsCustomer(InvoiceModel draft) =>
      mode != PaymentMode.full && draft.customer == null;

  /// The receipt prints in the payment currency; a debt sale has no
  /// payment, and debts are kept in USD, so it prints in USD.
  Currency get receiptCurrency =>
      mode == PaymentMode.debt ? Currency.usd : currency.currency;

  bool canSave(InvoiceModel draft) =>
      !saving &&
      saved == null &&
      draft.items.isNotEmpty &&
      !needsCustomer(draft);
}
