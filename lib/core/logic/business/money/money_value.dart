import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:meta/meta.dart';

/// An amount exactly as the server sent it (ADR-0005).
///
/// The server computes and rounds every amount; the app only parses and
/// shows it. So this type has no arithmetic, no conversion and no
/// rounding. It keeps the value as a whole number of ten-thousandths
/// ([scale]): the server sends USD with up to 4 decimals (`57.8556`) and SYP
/// with decimals (`332.5`). Parsing goes through the number's decimal text,
/// never through `double` maths.
@immutable
final class MoneyValue {
  const new(this.units, this.currency);

  /// Parses a JSON value: an `int`, a `double` (read through its shortest
  /// decimal text) or a decimal `String`. Throws [FormatException] for
  /// anything else, for a non-finite number, or for more than
  /// [maxDecimals] non-zero decimals.
  factory parse(Object? json, Currency currency) => switch (json) {
    final int whole => MoneyValue(whole * scale, currency),
    final double d when d.isFinite => MoneyValue(
      _parseDecimal(d.toString()),
      currency,
    ),
    final String text => MoneyValue(_parseDecimal(text.trim()), currency),
    _ => throw FormatException('Not an amount: $json'),
  };

  /// Ten-thousandths per unit of currency.
  static const scale = 10000;

  /// The most decimals the server sends.
  static const maxDecimals = 4;

  /// The amount in ten-thousandths of [currency] (`57.8556` → `578556`).
  final int units;
  final Currency currency;

  bool get isZero => units == 0;

  bool get isNegative => units < 0;

  /// Whether this is less than [other] (display only: a lowered price is
  /// shown as a discount). Both must be in the same currency.
  bool isLessThan(MoneyValue other) {
    if (other.currency != currency) {
      throw ArgumentError.value(other, 'other', 'Another currency');
    }
    return units < other.units;
  }

  /// The exact decimal text, without trailing zeros (`57.8556`, `332.5`,
  /// `0`). Used to send an amount back to the server.
  String toDecimalString() {
    final sign = units < 0 ? '-' : '';
    final abs = units.abs();
    final whole = abs ~/ scale;
    final fraction = (abs % scale)
        .toString()
        .padLeft(maxDecimals, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? '$sign$whole' : '$sign$whole.$fraction';
  }

  static final _decimal = RegExp(r'^(-)?(\d+)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$');

  static int _parseDecimal(String text) {
    final match = _decimal.firstMatch(text);
    if (match == null) throw FormatException('Not an amount: $text');
    final negative = match.group(1) != null;
    final whole = match.group(2)!;
    final fraction = match.group(3) ?? '';
    final exponent = int.parse(match.group(4) ?? '0');
    // digits × 10^(exponent - fraction.length), expressed in ten-thousandths.
    final digits = BigInt.parse('$whole$fraction');
    final shift = exponent - fraction.length + maxDecimals;
    final BigInt value;
    if (shift >= 0) {
      value = digits * BigInt.from(10).pow(shift);
    } else {
      final divisor = BigInt.from(10).pow(-shift);
      if (digits % divisor != BigInt.zero) {
        throw FormatException('More than $maxDecimals decimals: $text');
      }
      value = digits ~/ divisor;
    }
    if (!value.isValidInt) throw FormatException('Amount too large: $text');
    final units = value.toInt();
    return negative ? -units : units;
  }

  @override
  bool operator ==(Object other) =>
      other is MoneyValue && other.units == units && other.currency == currency;

  @override
  int get hashCode => Object.hash(units, currency);

  @override
  String toString() => 'MoneyValue(${toDecimalString()} ${currency.code})';
}
