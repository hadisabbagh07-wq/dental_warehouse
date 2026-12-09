import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';

/// A fixed rate (13,000 SYP per USD, as agreed for fake data).
final class FakeExchangeRateRepo implements ExchangeRateRepo {
  new({
    int sypPerUsd = 13000,
    DateTime? updatedAt,
    this.latency = const Duration(milliseconds: 200),
  }) : _rate = ExchangeRateModel(
         rate: ExchangeRate(sypPerUsd),
         updatedAt: updatedAt ?? DateTime.utc(2026, 12, 9, 8),
       );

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
