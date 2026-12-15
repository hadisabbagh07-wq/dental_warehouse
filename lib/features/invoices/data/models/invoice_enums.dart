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

/// `payment_method` / `payments[].method`. The app sends [cash] (the
/// default) or [bankTransfer]; [unknown] only comes from the server.
@JsonEnum(fieldRename: FieldRename.snake)
enum PaymentMethod { cash, bankTransfer, unknown }

/// `reissue.reason`. [unknown]: the app shows `reason_label`.
@JsonEnum()
enum ReissueReason {
  @JsonValue('return')
  returned,
  settlement,
  unknown,
}

/// `payment_mode` of finalize.
@JsonEnum()
enum PaymentMode { full, partial, debt }

/// `payment_currency`, `refund_currency`, `currency` of a payment.
@JsonEnum()
enum MoneyCurrency { usd, syp }

/// `settlement` of reissue.
@JsonEnum(fieldRename: FieldRename.snake)
enum ReturnSettlement { storeCredit, refund }
