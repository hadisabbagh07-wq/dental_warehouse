import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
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

  /// A server amount for display (ADR-0005): USD with 2 decimals, SYP with
  /// none. Only the shown digits are cut (half away from zero); the value
  /// itself is never changed or used in maths.
  String formatValue(MoneyValue value) {
    final sign = value.isNegative ? '-' : '';
    final abs = value.units.abs();
    return switch (value.currency) {
      Currency.syp =>
        '$sign${_grouped.format(_shown(abs, MoneyValue.scale))} $sypSuffix',
      Currency.usd => () {
        final cents = _shown(abs, MoneyValue.scale ~/ 100);
        final fraction = (cents % 100).toString().padLeft(2, '0');
        return '$sign\$${_grouped.format(cents ~/ 100)}.$fraction';
      }(),
    };
  }

  /// As [formatValue] without the SYP suffix (`3,150`, `$24.50`), for the
  /// columns of a printed receipt, whose words name the currency.
  String formatFigures(MoneyValue value) => switch (value.currency) {
    Currency.usd => formatValue(value),
    Currency.syp => formatValue(value).replaceFirst(' $sypSuffix', ''),
  };

  /// As [formatValue], for an amount inside Arabic text: a dollar amount
  /// is kept left to right (`يعادل $135.00`, not `يعادل 135.00$`).
  String formatValueInText(MoneyValue value) => switch (value.currency) {
    Currency.usd => '\u2066${formatValue(value)}\u2069',
    Currency.syp => formatValue(value),
  };

  /// The lowest price allowed, inside Arabic text: hidden decimals count
  /// up (`1309.25` → `1,310 ل.س`), so the shown price is always accepted.
  /// Display only.
  String formatLowestInText(MoneyValue value) {
    final step = switch (value.currency) {
      Currency.syp => MoneyValue.scale,
      Currency.usd => MoneyValue.scale ~/ 100,
    };
    return formatValueInText(
      MoneyValue((value.units + step - 1) ~/ step * step, value.currency),
    );
  }

  /// A server exchange rate (SYP per USD) as grouped whole lira: `13,000`
  /// (display only).
  String rateValue(MoneyValue rate) =>
      _grouped.format(_shown(rate.units.abs(), MoneyValue.scale));

  /// [abs] ten-thousandths shown in steps of [step], half away from zero.
  static int _shown(int abs, int step) => (abs + step ~/ 2) ~/ step;

  /// An exchange rate as lira per dollar, grouped: `13,000`.
  String rate(ExchangeRate rate) => _grouped.format(rate.sypPerUsd);
}
