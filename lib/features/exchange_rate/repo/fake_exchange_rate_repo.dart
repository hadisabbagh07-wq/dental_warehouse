import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';

/// A fixed rate (133 SYP per USD, the new pound, as agreed for fake data).
final class FakeExchangeRateRepo implements ExchangeRateRepo {
  new({int sypPerUsd = 133, this.latency = const Duration(milliseconds: 200)})
    : _rate = ExchangeRateModel(rate: ExchangeRate(sypPerUsd));

  final ExchangeRateModel _rate;
  final Duration latency;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  @override
  Future<ApiResult<ExchangeRateModel>> current() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const Failure(ApiError(ApiErrorType.network));
    return Success(_rate);
  }
}
