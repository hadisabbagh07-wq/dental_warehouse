import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:intl/intl.dart';

/// Formats money for display. CLAUDE.md section 6:
/// SYP `188,500 ل.س`, USD `$49.92`. Western digits, comma grouping.
///
/// Widgets never format money themselves; they call this.
final class MoneyFormatter {
  const new();

  static final _grouped = NumberFormat('#,##0', 'en_US');
  static const sypSuffix = 'ل.س';

  String format(Money money) {
    final sign = money.isNegative ? '-' : '';
    final abs = money.minorUnits.abs();
    return switch (money.currency) {
      Currency.syp => '$sign${_grouped.format(abs)} $sypSuffix',
      Currency.usd => () {
        final per = Currency.usd.minorUnitsPerMajor;
        final cents = (abs % per).toString().padLeft(2, '0');
        return '$sign\$${_grouped.format(abs ~/ per)}.$cents';
      }(),
    };
  }

  /// An exchange rate as lira per dollar, grouped: `13,000`.
  String rate(ExchangeRate rate) => _grouped.format(rate.sypPerUsd);
}
