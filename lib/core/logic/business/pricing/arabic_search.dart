/// Search text folding shared by the fake catalog and the offline cache.
/// The Laravel search applies the same rules (docs/api_contract.md).
///
/// Users type with or without hamza and taa marbuta, so: أ إ آ ٱ → ا,
/// ة → ه, ى → ي; diacritics and tatweel are dropped; Arabic-Indic and
/// Persian digits become ASCII; Latin is lowercased; spaces are collapsed.
String normalizeArabic(String text) {
  final out = StringBuffer();
  for (final rune in text.trim().toLowerCase().runes) {
    final mapped = _fold(rune);
    if (mapped != null) out.writeCharCode(mapped);
  }
  return out.toString().replaceAll(_spaces, ' ');
}

/// True when every word of [query] appears in [text] (after folding).
/// A blank query matches everything.
bool matchesSearch(String text, String query) {
  final haystack = normalizeArabic(text);
  return normalizeArabic(query)
      .split(' ')
      .where((w) => w.isNotEmpty)
      .every(haystack.contains);
}

final RegExp _spaces = RegExp(r'\s+');

int? _fold(int c) {
  // Diacritics (fathatan .. sukun, superscript alef) and tatweel.
  if ((c >= 0x064B && c <= 0x0652) || c == 0x0670 || c == 0x0640) {
    return null;
  }
  // Arabic-Indic and Persian digits.
  if (c >= 0x0660 && c <= 0x0669) return c - 0x0660 + 0x30;
  if (c >= 0x06F0 && c <= 0x06F9) return c - 0x06F0 + 0x30;
  return switch (c) {
    0x0623 || 0x0625 || 0x0622 || 0x0671 => 0x0627, // أ إ آ ٱ → ا
    0x0629 => 0x0647, // ة → ه
    0x0649 => 0x064A, // ى → ي
    _ => c,
  };
}
