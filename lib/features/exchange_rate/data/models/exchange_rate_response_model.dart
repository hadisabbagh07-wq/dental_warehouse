import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';

part 'exchange_rate_response_model.g.dart';

/// `data` of `GET /exchange-rates/current`:
/// `{ "usd_to_syp": 150, "currency": "SYP" }`.
@JsonSerializable(fieldRename: FieldRename.snake)
final class ExchangeRateResponseModel {
  const new({required this.usdToSyp, this.currency});

  factory fromJson(Map<String, Object?> json) =>
      _$ExchangeRateResponseModelFromJson(json);

  factory fromModel(ExchangeRateModel m) =>
      ExchangeRateResponseModel(usdToSyp: m.rate.sypPerUsd, currency: 'SYP');

  final int usdToSyp;
  final String? currency;

  Map<String, Object?> toJson() => _$ExchangeRateResponseModelToJson(this);

  /// Throws [InvalidDataException] for a rate that is not positive: a wrong
  /// rate would show wrong SYP prices.
  ExchangeRateModel toModel() {
    if (usdToSyp <= 0) {
      throw const InvalidDataException('usd_to_syp must be > 0');
    }
    return ExchangeRateModel(rate: ExchangeRate(usdToSyp));
  }
}
