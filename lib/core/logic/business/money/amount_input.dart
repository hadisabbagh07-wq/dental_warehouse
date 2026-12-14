import 'package:dental_warehouse/core/logic/business/money/amount_typing.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';

/// Error codes for [AmountInput.parse]; the UI maps them to Arabic copy.
abstract final class AmountError {
  static const invalid = 'amount_invalid';
  static const tooManyDecimals = 'amount_too_many_decimals';
}

/// Turns what a user typed into [Money] and back, without `double`.
///
/// Accepts Western, Arabic-Indic and Persian digits, `.` or `٫` as the
/// decimal point and `,` or `٬` as grouping. USD allows up to 2 decimals
/// (cents); SYP allows none. Blank text is "no amount" (`Valid(null)`).
/// Negative amounts are not accepted.
abstract final class AmountInput {
  /// The key under which [parse] reports its error.
  static const field = 'amount';

  /// Larger amounts are rejected so parsing can never overflow.
  static const _maxDigits = 15;

  static final _shape = RegExp(r'^[0-9]+(\.[0-9]+)?$');

  static Validated<Money?> parse(String text, Currency currency) {
    final clean = _normalize(text);
    if (clean.isEmpty) return const Valid(null);
    if (!_shape.hasMatch(clean)) return _invalid(AmountError.invalid);

    final [whole, ...rest] = clean.split('.');
    final fraction = rest.isEmpty ? '' : rest.single;
    final decimals = currency.minorUnitsPerMajor.toString().length - 1;
    if (fraction.length > decimals) {
      return _invalid(AmountError.tooManyDecimals);
    }
    final digits = '$whole${fraction.padRight(decimals, '0')}';
    final trimmed = digits.replaceFirst(RegExp('^0+(?=.)'), '');
    if (trimmed.length > _maxDigits) return _invalid(AmountError.invalid);
    return Valid(Money(int.parse(trimmed), currency));
  }

  /// As [parse], for an amount sent to the server as typed (a price edit,
  /// a paid amount): the same rules, the value kept as its decimal text.
  static Validated<MoneyValue?> parseValue(String text, Currency currency) =>
      switch (parse(text, currency)) {
        Valid(value: null) => const Valid(null),
        Valid() => Valid(MoneyValue.parse(_normalize(text), currency)),
        Invalid(:final fieldErrors) => Invalid(fieldErrors),
      };

  /// The editable text for a server amount, grouped as it is typed: USD
  /// with its 2 shown decimals, SYP whole (display only, as
  /// `MoneyFormatter.formatValue`).
  static String formatValue(MoneyValue value) {
    final decimals = value.currency.minorUnitsPerMajor.toString().length - 1;
    final step = MoneyValue.scale ~/ value.currency.minorUnitsPerMajor;
    final abs = value.units.abs();
    final shown = (abs + step ~/ 2) ~/ step;
    if (decimals == 0) return AmountTyping.group('$shown');
    final per = value.currency.minorUnitsPerMajor;
    final fraction = (shown % per).toString().padLeft(decimals, '0');
    return AmountTyping.group('${shown ~/ per}.$fraction');
  }

  /// The editable text for [money], grouped as it is typed
  /// ([AmountTyping]): `1,250.50` for USD, `500,000` for SYP.
  static String format(Money money) {
    final per = money.currency.minorUnitsPerMajor;
    if (per == 1) return AmountTyping.group('${money.minorUnits}');
    final decimals = per.toString().length - 1;
    final whole = money.minorUnits ~/ per;
    final fraction = (money.minorUnits % per).toString().padLeft(decimals, '0');
    return AmountTyping.group('$whole.$fraction');
  }

  static Invalid<Money?> _invalid(String code) => Invalid({
    field: [code],
  });

  static String _normalize(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.trim().runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(rune - 0x0660 + 0x30); // Arabic-Indic
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(rune - 0x06F0 + 0x30); // Persian
      } else if (rune == 0x066B) {
        buffer.write('.'); // Arabic decimal separator
      } else if (rune == 0x066C || rune == 0x2C) {
        // Grouping (Arabic thousands separator or comma) is dropped.
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}
