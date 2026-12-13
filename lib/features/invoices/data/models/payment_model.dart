import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'payment_model.g.dart';

/// A payment (docs/api_contract.md "Payment"): [amount] in [currency] as
/// the customer paid it; [value] is the server's pair.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class PaymentModel {
  const new({
    required this.id,
    required this.currency,
    required this.amount,
    required this.value,
    required this.exchangeRate,
    this.method = PaymentMethod.cash,
    this.note,
    this.paidAt,
    this.isVoided = false,
    this.allocations = const [],
  });

  factory fromJson(Map<String, Object?> json) => _$PaymentModelFromJson(json);

  Map<String, Object?> toJson() => _$PaymentModelToJson(this);

  final int id;
  final MoneyCurrency currency;

  @JsonKey(
    readValue: readAmountInCurrency,
    fromJson: _requiredAmount,
    toJson: amountToJson,
  )
  final MoneyValue amount;
  final MoneyPair value;

  @SypValueConverter()
  final MoneyValue exchangeRate;

  @JsonKey(unknownEnumValue: PaymentMethod.unknown)
  final PaymentMethod method;
  final String? note;
  final DateTime? paidAt;
  final bool isVoided;
  final List<PaymentAllocationModel> allocations;
}

MoneyValue _requiredAmount(Object? json) =>
    amountInCurrency(json) ?? (throw const FormatException('No amount'));

/// Which invoice a payment went to.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class PaymentAllocationModel {
  const new({
    required this.invoiceId,
    required this.invoiceNumber,
    required this.amountUsd,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$PaymentAllocationModelFromJson(json);

  Map<String, Object?> toJson() => _$PaymentAllocationModelToJson(this);

  final int invoiceId;
  final String invoiceNumber;

  @UsdValueConverter()
  final MoneyValue amountUsd;
}
