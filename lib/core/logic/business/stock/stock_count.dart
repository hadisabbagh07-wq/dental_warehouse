import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';

/// Error codes of a counted stock; the UI maps them to Arabic copy.
abstract final class StockCountError {
  /// The same code as the add-product counts, so one mapping names it.
  static const String invalid = ProductDraftError.countInvalid;
  static const negative = 'count_negative';
}

/// A stock count (admin): the pieces really on the shelf, in the base unit,
/// against the server's quantity. The server only takes the difference.
abstract final class StockCount {
  static const countField = 'counted';

  static final _whole = RegExp(r'^[0-9]{1,9}$');
  static final _negative = RegExp(r'^[-\u2212][0-9]+$');

  /// Null while the field is blank. Arabic-Indic digits are accepted.
  static Validated<int?> parse(String text) {
    final clean = ProductDraft.asciiDigits(text.trim());
    if (clean.isEmpty) return const Valid(null);
    if (_whole.hasMatch(clean)) return Valid(int.parse(clean));
    return Invalid({
      countField: [
        if (_negative.hasMatch(clean))
          StockCountError.negative
        else
          StockCountError.invalid,
      ],
    });
  }

  /// What to add (positive) or take away (negative) to reach [counted].
  static int difference({required int counted, required int current}) =>
      counted - current;
}

/// Why the stock is corrected. [note] is what the server keeps with the
/// movement and the dashboard shows, so it is Arabic in every app language.
enum StockReason {
  count('جرد'),
  damaged('تالف'),
  lost('فقدان'),
  correction('تصحيح خطأ'),

  /// Written by the admin.
  other('');

  new(this.note);

  final String note;

  /// The note to send; null when [other] has no [text] yet.
  String? noteWith(String text) {
    if (this != StockReason.other) return note;
    final own = text.trim();
    return own.isEmpty ? null : own;
  }
}
