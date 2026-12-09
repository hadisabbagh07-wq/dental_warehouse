import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

export 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';

part 'exchange_rate_model.freezed.dart';

/// The current SYP/USD rate set by the Super Admin. Shared by the catalog
/// and (later) invoices, which snapshot it.
@freezed
abstract class ExchangeRateModel with _$ExchangeRateModel {
  const factory({
    required ExchangeRate rate,
    required DateTime updatedAt,

    /// Set when served from the device cache (offline): when it was saved.
    DateTime? cachedAt,
  }) = _ExchangeRateModel;
}
