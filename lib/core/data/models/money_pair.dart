import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'money_pair.g.dart';

/// Every amount the server sends, in both currencies: `{usd, syp}`
/// (docs/api_contract.md). Both values are the server's own; the app never
/// derives one from the other.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class MoneyPair {
  const new({required this.usd, required this.syp});

  factory fromJson(Map<String, Object?> json) => _$MoneyPairFromJson(json);

  @UsdValueConverter()
  final MoneyValue usd;

  @SypValueConverter()
  final MoneyValue syp;

  /// The side for [currency].
  MoneyValue inCurrency(Currency currency) => switch (currency) {
    Currency.usd => usd,
    Currency.syp => syp,
  };

  Map<String, Object?> toJson() => _$MoneyPairToJson(this);

  @override
  bool operator ==(Object other) =>
      other is MoneyPair && other.usd == usd && other.syp == syp;

  @override
  int get hashCode => Object.hash(usd, syp);

  @override
  String toString() =>
      'MoneyPair(${usd.toDecimalString()} USD, '
      '${syp.toDecimalString()} SYP)';
}

/// Reads a USD amount through its decimal text; writes it back as a number.
final class UsdValueConverter implements JsonConverter<MoneyValue, Object?> {
  const new();

  @override
  MoneyValue fromJson(Object? json) => MoneyValue.parse(json, Currency.usd);

  @override
  Object? toJson(MoneyValue value) => num.parse(value.toDecimalString());
}

/// Reads a SYP amount through its decimal text; writes it back as a number.
final class SypValueConverter implements JsonConverter<MoneyValue, Object?> {
  const new();

  @override
  MoneyValue fromJson(Object? json) => MoneyValue.parse(json, Currency.syp);

  @override
  Object? toJson(MoneyValue value) => num.parse(value.toDecimalString());
}
