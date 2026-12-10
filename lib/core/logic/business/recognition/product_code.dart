import 'package:meta/meta.dart';

/// What a scanned code is, before any lookup.
///
/// * [InternalProductCode]: the warehouse's own printed label, `DW-` and
///   exactly 6 digits (`DW-000123`), for products without a manufacturer
///   barcode. The server assigns it once; see docs/api_contract.md.
/// * [EanProductCode]: a manufacturer GTIN whose GS1 check digit is right
///   (EAN-8, EAN-13, UPC-A, GTIN-14, or the GTIN inside a GS1 DataMatrix).
/// * [OtherProductCode]: anything else readable; the server may still
///   know it.
/// * [InvalidProductCode]: blank, a broken `DW-` label, or a GTIN with a
///   wrong check digit (a misread): the scanner says so instead of
///   "not found".
@immutable
sealed class ProductCode {
  const new();

  /// Classifies [raw] as read by the scanner.
  factory parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return const InvalidProductCode('', InvalidCodeReason.empty);
    }
    if (text.toUpperCase().startsWith(InternalProductCode.prefix)) {
      final match = _internal.firstMatch(text.toUpperCase());
      final number = match == null ? 0 : int.parse(match.group(1)!);
      return number == 0
          ? InvalidProductCode(text, InvalidCodeReason.badInternal)
          : InternalProductCode(number);
    }
    final gs1 = _gs1Gtin(text);
    if (gs1 != null) return _gtin(gs1, gs1);
    if (_digits.hasMatch(text)) {
      switch (text.length) {
        case 12 || 13 || 14:
          return _gtin(text, text);
        case 8:
          // A UPC-E is also 8 digits with another check rule: only a
          // passing EAN-8 is treated as one.
          return gs1CheckDigitOk(text)
              ? EanProductCode(text)
              : OtherProductCode(text);
      }
    }
    return OtherProductCode(text);
  }

  /// The text used to look the product up (`GET /products/by-code/{code}`).
  String get value;
}

final class InternalProductCode extends ProductCode {
  const new(this.number);

  static const prefix = 'DW-';
  static const digits = 6;
  static const maxNumber = 999999;

  /// The label number, 1 to [maxNumber].
  final int number;

  /// The label text for [number] (`DW-000123`), as the dashboard prints it.
  static String labelFor(int number) {
    if (number < 1 || number > maxNumber) {
      throw ArgumentError.value(number, 'number', 'must be 1..$maxNumber');
    }
    return '$prefix${number.toString().padLeft(digits, '0')}';
  }

  @override
  String get value => labelFor(number);

  @override
  bool operator ==(Object other) =>
      other is InternalProductCode && other.number == number;

  @override
  int get hashCode => number.hashCode;

  @override
  String toString() => 'InternalProductCode($value)';
}

final class EanProductCode extends ProductCode {
  /// [gtin] is 8, 13 or 14 digits with a valid check digit. UPC-A and
  /// GTIN-14 with a leading 0 are stored in their 13-digit form, so one
  /// product has one lookup value.
  const new(this.gtin);

  final String gtin;

  @override
  String get value => gtin;

  @override
  bool operator ==(Object other) =>
      other is EanProductCode && other.gtin == gtin;

  @override
  int get hashCode => gtin.hashCode;

  @override
  String toString() => 'EanProductCode($gtin)';
}

final class OtherProductCode extends ProductCode {
  const new(this.text);

  final String text;

  @override
  String get value => text;

  @override
  bool operator ==(Object other) =>
      other is OtherProductCode && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'OtherProductCode($text)';
}

enum InvalidCodeReason { empty, badInternal, badChecksum }

final class InvalidProductCode extends ProductCode {
  const new(this.raw, this.reason);

  final String raw;
  final InvalidCodeReason reason;

  @override
  String get value => raw;

  @override
  bool operator ==(Object other) =>
      other is InvalidProductCode && other.raw == raw && other.reason == reason;

  @override
  int get hashCode => Object.hash(raw, reason);

  @override
  String toString() => 'InvalidProductCode($raw, ${reason.name})';
}

/// True when [digits] (all ASCII digits, at least 2) ends in a correct
/// GS1 mod-10 check digit. Used by EAN-8/13, UPC-A and GTIN-14.
bool gs1CheckDigitOk(String digits) {
  if (digits.length < 2 || !_digits.hasMatch(digits)) return false;
  var sum = 0;
  for (var i = digits.length - 2, weight = 3; i >= 0; i--) {
    sum += (digits.codeUnitAt(i) - 0x30) * weight;
    weight = weight == 3 ? 1 : 3;
  }
  return (10 - sum % 10) % 10 == digits.codeUnitAt(digits.length - 1) - 0x30;
}

final RegExp _internal = RegExp(r'^DW-(\d{6})$');
final RegExp _digits = RegExp(r'^\d+$');

/// GS1 element strings: `01` + 14-digit GTIN at the start, raw (FNC1 as
/// GS) or human-readable with brackets.
final RegExp _gs1Raw = RegExp(r'^01(\d{14})(?:\d{2}|\x1d|$)');
final RegExp _gs1Bracketed = RegExp(r'^\(01\)(\d{14})');

String? _gs1Gtin(String text) {
  final bracketed = _gs1Bracketed.firstMatch(text);
  if (bracketed != null) return bracketed.group(1);
  // A plain 16-digit "01…" number would be ambiguous, so the raw form
  // needs more data after the GTIN (another AI or FNC1) or exactly 16.
  if (text.length < 16) return null;
  return _gs1Raw.firstMatch(text)?.group(1);
}

ProductCode _gtin(String digits, String raw) {
  if (!gs1CheckDigitOk(digits)) {
    return InvalidProductCode(raw, InvalidCodeReason.badChecksum);
  }
  return switch (digits.length) {
    12 => EanProductCode('0$digits'),
    14 when digits.startsWith('0') => EanProductCode(digits.substring(1)),
    _ => EanProductCode(digits),
  };
}
