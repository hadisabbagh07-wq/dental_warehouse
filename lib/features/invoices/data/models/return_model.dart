import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'return_model.g.dart';

/// A return (docs/api_contract.md "Return"). [deferred] = tapped, waiting
/// for the reissue.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class ReturnModel {
  const new({
    required this.id,
    required this.returnNumber,
    required this.invoice,
    required this.total,
    required this.settlement,
    this.customer,
    this.processedBy,
    this.deferred = false,
    this.reissuedInvoiceId,
    this.reason,
    this.windowOverridden = false,
    this.returnedAt,
    this.items = const [],
  });

  factory fromJson(Map<String, Object?> json) => _$ReturnModelFromJson(json);

  Map<String, Object?> toJson() => _$ReturnModelToJson(this);

  final int id;
  final String returnNumber;
  final InvoiceRefModel invoice;
  final PersonRefModel? customer;
  final PersonRefModel? processedBy;
  final MoneyPair total;
  final ReturnSettlementModel settlement;
  final bool deferred;
  final int? reissuedInvoiceId;
  final String? reason;
  final bool windowOverridden;
  final DateTime? returnedAt;
  final List<ReturnItemModel> items;
}

/// `settlement`: the server reduces the debt first, then gives store
/// credit or a refund.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class ReturnSettlementModel {
  const new({
    required this.debtReduced,
    required this.storeCredit,
    required this.refund,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ReturnSettlementModelFromJson(json);

  Map<String, Object?> toJson() => _$ReturnSettlementModelToJson(this);

  final MoneyPair debtReduced;
  final MoneyPair storeCredit;
  final RefundModel refund;
}

/// `settlement.refund`: not a MoneyPair. [usd] is its value in USD;
/// [amount] is what was handed back, in [currency] (`null` when nothing
/// was refunded).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class RefundModel {
  const new({required this.usd, this.currency, this.amount, this.method});

  factory fromJson(Map<String, Object?> json) => _$RefundModelFromJson(json);

  Map<String, Object?> toJson() => _$RefundModelToJson(this);

  @UsdValueConverter()
  final MoneyValue usd;
  final MoneyCurrency? currency;

  @JsonKey(
    readValue: readAmountInCurrency,
    fromJson: amountInCurrency,
    toJson: amountToJson,
  )
  final MoneyValue? amount;

  @JsonKey(unknownEnumValue: PaymentMethod.unknown)
  final PaymentMethod? method;
}

/// One returned line.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class ReturnItemModel {
  const new({
    required this.invoiceItemId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.restocked = true,
    this.unitName,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ReturnItemModelFromJson(json);

  Map<String, Object?> toJson() => _$ReturnItemModelToJson(this);

  final int invoiceItemId;
  final int productId;
  final String productName;
  final int quantity;
  final bool restocked;

  /// The unit of [quantity]; null for a product without units.
  final String? unitName;
  final MoneyPair unitPrice;
  final MoneyPair lineTotal;
}

/// `data` of tapping an item to return: the return so far and the
/// invoice after it.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class ReturnTapModel {
  const new({required this.returned, required this.invoice});

  factory fromJson(Map<String, Object?> json) => _$ReturnTapModelFromJson(json);

  Map<String, Object?> toJson() => _$ReturnTapModelToJson(this);

  @JsonKey(name: 'return')
  final ReturnModel returned;
  final InvoiceModel invoice;
}

/// For an amount whose currency is the sibling `currency` key: reads both.
Object? readAmountInCurrency(Map<dynamic, dynamic> json, String key) => {
  'value': json[key],
  'currency': json['currency'],
};

/// Parses what [readAmountInCurrency] read; `null` when the amount is.
MoneyValue? amountInCurrency(Object? json) {
  final map = json! as Map<Object?, Object?>;
  final value = map['value'];
  if (value == null) return null;
  final currency = switch (map['currency']) {
    'usd' => Currency.usd,
    'syp' => Currency.syp,
    final other => throw FormatException('Unknown currency: $other'),
  };
  return MoneyValue.parse(value, currency);
}

/// Writes an amount as the number of its exact decimal text.
num? amountToJson(MoneyValue? value) =>
    value == null ? null : num.parse(value.toDecimalString());
