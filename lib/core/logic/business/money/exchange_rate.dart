import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:meta/meta.dart';

/// Syrian pounds per 1 US dollar, set by the Super Admin.
@immutable
final class ExchangeRate {
  new(this.sypPerUsd) {
    if (sypPerUsd <= 0) {
      throw ArgumentError.value(sypPerUsd, 'sypPerUsd', 'must be positive');
    }
  }

  final int sypPerUsd;

  /// Converts a USD amount to SYP.
  ///
  /// This is the only place in the app where money is rounded. The result is
  /// rounded half-up to 1 SYP; negative amounts round half away from zero so
  /// a refund mirrors its sale exactly.
  Money toSyp(Money usd) {
    if (usd.currency != Currency.usd) {
      throw ArgumentError('toSyp expects USD, got ${usd.currency.code}.');
    }
    final perMajor = Currency.usd.minorUnitsPerMajor;
    final scaled = usd.minorUnits * sypPerUsd; // SYP x 100
    final whole = scaled ~/ perMajor;
    final remainder = scaled.remainder(perMajor).abs();
    final roundAway = remainder * 2 >= perMajor;
    final lira = roundAway ? whole + scaled.sign : whole;
    return Money.syp(lira);
  }

  @override
  bool operator ==(Object other) =>
      other is ExchangeRate && other.sypPerUsd == sypPerUsd;

  @override
  int get hashCode => sypPerUsd.hashCode;

  @override
  String toString() => 'ExchangeRate($sypPerUsd SYP/USD)';
}
