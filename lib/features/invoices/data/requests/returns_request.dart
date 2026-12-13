import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:json_annotation/json_annotation.dart';

part 'returns_request.g.dart';

/// `POST /invoices/{id}/reissue`.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class ReissueRequest {
  const new({
    required this.settlement,
    this.refundCurrency,
    this.refundMethod,
    this.reason,
  });

  final ReturnSettlement settlement;

  /// Only with [ReturnSettlement.refund].
  final MoneyCurrency? refundCurrency;
  final PaymentMethod? refundMethod;
  final String? reason;

  Map<String, Object?> toJson() => _$ReissueRequestToJson(this);
}

/// `POST /invoices/{id}/payments` ("تسديد دين"): [amount] in [currency].
@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
final class PayInvoiceRequest {
  const new({
    required this.amount,
    required this.currency,
    this.method = PaymentMethod.cash,
  });

  @JsonKey(toJson: amountJson)
  final MoneyValue amount;
  final MoneyCurrency currency;
  final PaymentMethod method;

  Map<String, Object?> toJson() => _$PayInvoiceRequestToJson(this);
}
