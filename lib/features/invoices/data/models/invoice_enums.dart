import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:json_annotation/json_annotation.dart';

/// `status` of an invoice (docs/api_contract.md). [unknown] is any other
/// value: the app shows `status_label` then.
@JsonEnum()
enum InvoiceStatus {
  draft,
  @JsonValue('final')
  finalized,
  cancelled,
  replaced,
  unknown,
}

/// `payment.status`. [unknown]: the app shows `payment.summary`.
@JsonEnum()
enum PaymentStatus { unpaid, partial, paid, unknown }

/// `payment_method` / `payments[].method`: [cash] (the default, "نقدي"),
/// [card] ("بطاقة") or [bankTransfer] ("تحويل بنكي"); [unknown] only comes
/// from the server.
@JsonEnum(fieldRename: FieldRename.snake)
enum PaymentMethod { cash, card, bankTransfer, unknown }

/// `reissue.reason`. [unknown]: the app shows `reason_label`.
@JsonEnum()
enum ReissueReason {
  @JsonValue('return')
  returned,
  settlement,
  unknown,
}

/// `payment_mode` of finalize: "مدفوعة" or "دين". The app never sends
/// `partial` (CLAUDE.md §1); a later payment is a debt payment.
@JsonEnum()
enum PaymentMode { full, debt }

/// `payment_currency`, `refund_currency`, `currency` of a payment.
@JsonEnum()
enum MoneyCurrency {
  usd,
  syp;

  factory of(Currency currency) => switch (currency) {
    Currency.usd => usd,
    Currency.syp => syp,
  };

  Currency get currency => switch (this) {
    usd => Currency.usd,
    syp => Currency.syp,
  };
}

/// `settlement` of reissue.
@JsonEnum(fieldRename: FieldRename.snake)
enum ReturnSettlement { storeCredit, refund }
