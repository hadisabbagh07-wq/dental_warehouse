import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// The SYP/USD rate set by the Super Admin. Read-only in the app.
abstract interface class ExchangeRateRepo {
  /// When offline, the last rate fetched (`cachedAt` is set).
  Future<ApiResult<ExchangeRateModel>> current();
}
