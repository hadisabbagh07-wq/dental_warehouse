import 'dart:convert';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/exchange_rate/data/models/exchange_rate_response_model.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/web_services/exchange_rate_web_services.dart';

/// [ExchangeRateRepo] over `GET /exchange-rates/current`, keeping the last rate in
/// Hive for offline use.
final class ExchangeRateRepoImpl implements ExchangeRateRepo {
  new(this._api, this._cache, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final ExchangeRateWebServices _api;
  final CachingServices _cache;
  final DateTime Function() _clock;

  @override
  Future<ApiResult<ExchangeRateModel>> current() async {
    final response = await apiCall(_api.current);
    final result = switch (response) {
      Success(:final data) => await ErrorHandler.guard(
        () async => data.toModel(),
      ),
      Failure(:final error) => Failure<ExchangeRateModel>(error),
    };
    switch (result) {
      case Success(:final data):
        await _cache.putString(
          KKeys.exchangeRate,
          jsonEncode({
            'saved_at': _clock().toUtc().toIso8601String(),
            'rate': ExchangeRateResponseModel.fromModel(data).toJson(),
          }),
        );
        return result;
      case Failure(:final error)
          when error.type == ApiErrorType.network ||
              error.type == ApiErrorType.timeout:
        final cached = _cached();
        return cached == null ? result : Success(cached);
      case Failure():
        return result;
    }
  }

  ExchangeRateModel? _cached() {
    final raw = _cache.getString(KKeys.exchangeRate);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      return ExchangeRateResponseModel.fromJson(
            json['rate']! as Map<String, Object?>,
          )
          .toModel()
          .copyWith(cachedAt: DateTime.parse(json['saved_at']! as String));
      // Anything wrong with stored data means "no cache".
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return null;
    }
  }
}
