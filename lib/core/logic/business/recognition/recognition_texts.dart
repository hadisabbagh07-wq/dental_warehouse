import 'package:dental_warehouse/core/logic/business/pricing/arabic_search.dart';

/// `products.recognition_texts`: free texts printed on the box (names,
/// numbers, codes), used only to recognize a product from its photo. The
/// product's name stays the only name on screens, invoices and receipts.
abstract final class RecognitionTexts {
  /// The Laravel key.
  static const field = 'recognition_texts';

  /// The most texts one product can have.
  static const max = 5;

  /// The longest text the server takes (the shortest is 2).
  static const maxLength = 100;

  /// A line of the photo shorter than this (letters and digits) says
  /// nothing about the product.
  static const _minLine = 3;

  /// [texts] as saved: trimmed, single spaces, no blanks and no repeats
  /// (letter case ignored), in the same order. A "|" between spaces is
  /// dropped: the server refuses it (it separates texts in its Excel file).
  static List<String> clean(Iterable<String> texts) {
    final seen = <String>{};
    return [
      for (final raw in texts)
        if (raw.replaceAll(_bars, ' ').replaceAll(_spaces, ' ').trim()
            case final text
            when text.isNotEmpty && seen.add(normalizeArabic(text)))
          text,
    ];
  }

  /// The lines of a photo's text that could be linked to a product: Latin
  /// letters or digits, as printed, without repeats.
  static List<String> linesOf(String text) => clean([
    for (final line in text.split(_newLines))
      if (_latin.allMatches(line).length >= _minLine) _cut(line),
  ]);

  /// At most [maxLength], ending after a whole word where there is one.
  static String _cut(String raw) {
    final line = raw.trim();
    if (line.length <= maxLength) return line;
    final space = line.lastIndexOf(' ', maxLength);
    return line.substring(0, space > 0 ? space : maxLength);
  }

  /// What the product keeps after adding [added] to [current]. Nothing is
  /// taken off but [removing]. May be longer than [max]: the caller asks
  /// what to remove.
  static List<String> merge(
    List<String> current,
    List<String> added, {
    Set<String> removing = const {},
  }) => clean([
    for (final text in current)
      if (!removing.contains(text)) text,
    ...added,
  ]);

  /// The first of the server's field errors about the texts
  /// (`recognition_texts` or `recognition_texts.2`).
  static String? errorIn(Map<String, List<String>> fieldErrors) => fieldErrors
      .entries
      .where((e) => isField(e.key))
      .expand((e) => e.value)
      .firstOrNull;

  static bool isField(String key) => key.split('.').first == field;

  static final RegExp _bars = RegExp(r'(?<!\S)\|(?!\S)');
  static final RegExp _spaces = RegExp(r'\s+');
  static final RegExp _newLines = RegExp(r'[\r\n]+');
  static final RegExp _latin = RegExp('[A-Za-z0-9]');
}
