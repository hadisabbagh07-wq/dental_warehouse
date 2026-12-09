import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:meta/meta.dart';

/// The text of an amount field after an edit, and where the cursor goes.
@immutable
final class AmountEdit {
  const new(this.text, this.cursor);

  final String text;
  final int cursor;

  @override
  bool operator ==(Object other) =>
      other is AmountEdit && other.text == text && other.cursor == cursor;

  @override
  int get hashCode => Object.hash(text, cursor);

  @override
  String toString() => 'AmountEdit("$text", $cursor)';
}

/// Formats an amount while it is typed: `1000000` → `1,000,000` (USD keeps
/// up to two decimals, SYP none). `AmountInput.parse` reads the result
/// back to `Money`, grouping included. Pure: the Flutter text formatter
/// only calls [reformat].
abstract final class AmountTyping {
  /// [old] → [typed] with the cursor at [cursor] in [typed]. Arabic-Indic
  /// digits become 0-9; anything that is not a digit or the decimal point
  /// is dropped (a pasted "$1,250.50" keeps 1250.50). Backspace over a
  /// separator deletes the digit before it. The cursor stays after the
  /// same digit it followed.
  static AmountEdit reformat({
    required String old,
    required String typed,
    required int cursor,
    required Currency currency,
  }) {
    final decimals = currency.minorUnitsPerMajor.toString().length - 1;
    final at = cursor.clamp(0, typed.length);
    var before = _significant(typed.substring(0, at), decimals > 0);
    var all = _significant(typed, decimals > 0);

    // Only a separator went: the user meant the digit before it.
    final removedSeparator =
        typed.length < old.length &&
        all == _significant(old, decimals > 0) &&
        before.isNotEmpty;
    if (removedSeparator) {
      all = all.substring(0, before.length - 1) + all.substring(before.length);
      before = before.substring(0, before.length - 1);
    }

    // One decimal point, and no more decimals than the currency has.
    var kept = 0;
    final buffer = StringBuffer();
    var seenDot = false;
    var fraction = 0;
    for (var i = 0; i < all.length; i++) {
      final c = all[i];
      var keep = true;
      if (c == '.') {
        keep = !seenDot;
        seenDot = true;
      } else if (seenDot) {
        keep = fraction < decimals;
        if (keep) fraction++;
      }
      if (keep) {
        buffer.write(c);
        if (i < before.length) kept++;
      }
    }
    var clean = buffer.toString();
    // No leading zeros in the whole part ("007" → "7"), but keep "0.5".
    while (clean.length > 1 && clean[0] == '0' && clean[1] != '.') {
      clean = clean.substring(1);
      if (kept > 0) kept--;
    }
    final text = group(clean);
    return AmountEdit(text, _position(text, kept));
  }

  /// `1234567.5` → `1,234,567.5`.
  static String group(String clean) {
    final dot = clean.indexOf('.');
    final whole = dot < 0 ? clean : clean.substring(0, dot);
    final rest = dot < 0 ? '' : clean.substring(dot);
    final out = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
      out.write(whole[i]);
    }
    return '$out$rest';
  }

  /// Digits (0-9) and, when [dot], decimal points, from [raw].
  static String _significant(String raw, bool dot) {
    final out = StringBuffer();
    for (final rune in raw.runes) {
      if (rune >= 0x30 && rune <= 0x39) {
        out.writeCharCode(rune);
      } else if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(rune - 0x0660 + 0x30); // Arabic-Indic
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(rune - 0x06F0 + 0x30); // Persian
      } else if (dot && (rune == 0x2E || rune == 0x066B)) {
        out.write('.');
      }
    }
    return out.toString();
  }

  /// The offset in [text] just after its [count]-th digit or point.
  static int _position(String text, int count) {
    if (count == 0) return 0;
    var seen = 0;
    for (var i = 0; i < text.length; i++) {
      if (text[i] != ',') seen++;
      if (seen == count) return i + 1;
    }
    return text.length;
  }
}
