import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_checkout_state.freezed.dart';

/// The credit-limit check for the debt this sale would add (D2).
@freezed
sealed class CreditCheck with _$CreditCheck {
  /// No debt is added (cash, or no customer yet).
  const factory none() = CreditCheckNone;

  const factory checking() = CreditCheckChecking;

  /// Within the limit, or no limit.
  const factory ok() = CreditCheckOk;

  /// A warning, never a block. [limit] and [over] only for `viewDebts`.
  const factory exceeded({Money? limit, Money? over}) = CreditCheckExceeded;

  /// The status could not be read; the sale may still be saved.
  const factory unavailable() = CreditCheckUnavailable;
}

/// The payment sheet: how the sale is paid and the save.
@freezed
abstract class SaleCheckoutState with _$SaleCheckoutState {
  const factory({
    @Default(PaymentType.cash) PaymentType type,

    /// What was typed as paid (partial only).
    @Default('') String paidText,

    /// The paid amount, once [paidText] parses; null when blank.
    Money? paid,

    /// An `AmountError` code for [paidText].
    String? paidError,

    /// Paid now and added to the debt, or the reasons it cannot be saved.
    PaymentResult? settlement,
    @Default(CreditCheck.none()) CreditCheck credit,
    @Default(false) bool saving,

    /// Set once the server saved the sale.
    SaleInvoiceModel? saved,

    /// The last save failed: [rejection] when the server refused the sale
    /// (lines, customer, paid, rate), else only [error].
    ApiError? error,
    SaleRejectionModel? rejection,
  }) = _SaleCheckoutState;

  const new _();

  bool get canSave => !saving && saved == null && settlement is PaymentSettled;
}
