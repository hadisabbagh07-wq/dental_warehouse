import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'exchange_rate_response_model.freezed.dart';
part 'exchange_rate_response_model.g.dart';

/// Response of `GET /exchange-rate`: `{ "syp_per_usd": 13000,
/// "updated_at": "2026-12-09T08:00:00Z" }`.
@freezed
abstract class ExchangeRateResponseModel with _$ExchangeRateResponseModel {
  const factory({
    @JsonKey(name: 'syp_per_usd') required int sypPerUsd,
    @JsonKey(name: 'updated_at') required String updatedAt,
  }) = _ExchangeRateResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$ExchangeRateResponseModelFromJson(json);

  factory fromModel(ExchangeRateModel m) => ExchangeRateResponseModel(
    sypPerUsd: m.rate.sypPerUsd,
    updatedAt: m.updatedAt.toUtc().toIso8601String(),
  );

  /// Throws [InvalidDataException] for a rate that is not positive or a
  /// date that does not parse: a wrong rate would show wrong SYP prices.
  ExchangeRateModel toModel() {
    if (sypPerUsd <= 0) {
      throw const InvalidDataException('syp_per_usd must be > 0');
    }
    final at = DateTime.tryParse(updatedAt);
    if (at == null) throw const InvalidDataException('bad updated_at');
    return ExchangeRateModel(rate: ExchangeRate(sypPerUsd), updatedAt: at);
  }
}
