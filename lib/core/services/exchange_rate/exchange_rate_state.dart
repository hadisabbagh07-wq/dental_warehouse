import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'exchange_rate_state.freezed.dart';

@freezed
sealed class ExchangeRateState with _$ExchangeRateState {
  const factory initial() = ExchangeRateInitial;
  const factory loading() = ExchangeRateLoading;

  /// [model] may be from the device cache (`cachedAt` set) when offline.
  const factory ready(ExchangeRateModel model) = ExchangeRateReady;

  /// No rate at all: prices are shown in USD with a note.
  const factory unavailable(ApiError error) = ExchangeRateUnavailable;

  const new _();

  /// The rate to convert with, or null (show USD).
  ExchangeRate? get rate => switch (this) {
    ExchangeRateReady(:final model) => model.rate,
    _ => null,
  };
}
