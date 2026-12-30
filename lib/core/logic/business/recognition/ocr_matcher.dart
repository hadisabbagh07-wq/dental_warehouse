import 'dart:math' as math;

import 'package:dental_warehouse/core/logic/business/pricing/arabic_search.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:meta/meta.dart';

/// What the on-device OCR matcher knows about a product (from the
/// cached catalog; no prices).
@immutable
final class OcrCatalogEntry {
  const new({
    required this.productId,
    required this.name,
    required this.sku,
    this.brand,
    this.texts = const [],
  });

  final int productId;
  final String name;
  final String sku;
  final String? brand;

  /// What is printed on the box (`recognition_texts`).
  final List<String> texts;
}

/// Scores the catalog against text read from a box (`OcrRecognizer`).
///
/// ML Kit reads Latin script only (Phase 5 decision D4), so matching uses
/// the Latin words and numbers of names, brands and SKUs:
/// * the SKU printed on the box (`REF CMP-102`, also when OCR splits it)
///   scores [skuScore];
/// * otherwise the share of the name's Latin words found, weighted by
///   length (`Z350` says more than `XT`), times .75, plus .15 when the
///   brand is found too. A name needs at least one telling word (4+
///   letters, or 3+ with a digit) so `IX GP` alone matches nothing, and a
///   brand alone is never a match;
/// * each of the product's recognition texts is scored on its own and only
///   the best one counts, so one text found on the box is enough. A text of
///   digits or codes only (`7018A2`, `12345`) is matched like the SKU. Any
///   other is scored like the name, forgives no slip in a word with a
///   digit, and counts in full when all of it is printed in order
///   (`IX GP`);
/// * one OCR slip is forgiven in words of 5+ letters.
///
/// Returns at most [max] candidates scoring [minScore] or more, best
/// first.
List<RecognitionCandidate> matchOcrText(
  String text,
  Iterable<OcrCatalogEntry> catalog, {
  int max = 5,
  double minScore = .3,
  double skuScore = .9,
}) {
  final tokens = ocrTokens(text);
  if (tokens.isEmpty) return const [];
  final tokenSet = tokens.toSet();
  final joined = <String>{
    ...tokenSet,
    for (var i = 0; i + 1 < tokens.length; i++) tokens[i] + tokens[i + 1],
    for (var i = 0; i + 2 < tokens.length; i++)
      tokens[i] + tokens[i + 1] + tokens[i + 2],
  };

  final found = <RecognitionCandidate>[];
  for (final entry in catalog) {
    final sku = _compact(entry.sku);
    final skuHit = sku.length >= 3 && joined.contains(sku);
    final name = _nameScore(entry.name, entry.brand, tokenSet);
    final text = entry.texts.fold<double>(
      0,
      (best, t) => math.max(
        best,
        _isCode(t)
            ? (_printed(t, joined, min: 3) ? skuScore : 0.0)
            : _nameScore(
                t,
                entry.brand,
                tokenSet,
                whole: _printed(t, joined, min: 4),
                exactCodes: true,
              ),
      ),
    );
    final score = math.max(skuHit ? skuScore : 0.0, math.max(name, text));
    if (score >= minScore) {
      found.add(
        RecognitionCandidate(
          productId: entry.productId,
          score: (score * 1000).round() / 1000,
          source: RecognitionSource.ocr,
          reason: skuHit
              ? 'sku'
              : text > name
              ? 'text'
              : 'name',
        ),
      );
    }
  }
  found.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.productId.compareTo(b.productId);
  });
  return List.unmodifiable(found.take(max));
}

/// Words of [text] after [normalizeArabic], split on anything that is not
/// a letter or digit.
List<String> ocrTokens(String text) =>
    normalizeArabic(text)
        .split(_separators)
        .where((t) => t.isNotEmpty)
        .toList();

/// True when [a] and [b] differ by at most one letter changed, added or
/// removed.
bool withinOneEdit(String a, String b) {
  if (a == b) return true;
  if ((a.length - b.length).abs() > 1) return false;
  final (short, long) = a.length <= b.length ? (a, b) : (b, a);
  var i = 0;
  var j = 0;
  var edits = 0;
  while (i < short.length && j < long.length) {
    if (short.codeUnitAt(i) == long.codeUnitAt(j)) {
      i++;
      j++;
      continue;
    }
    if (++edits > 1) return false;
    if (short.length == long.length) i++;
    j++;
  }
  return edits + (long.length - j) + (short.length - i) <= 1;
}

final RegExp _separators = RegExp('[^a-z0-9\u0621-\u064A]+');
final RegExp _latin = RegExp(r'^[a-z0-9]+$');
final RegExp _hasDigit = RegExp(r'\d');
final RegExp _spaces = RegExp(r'\s+');

String _compact(String text) => ocrTokens(text).join();

/// Digits and codes only: every word of [text] has a digit.
bool _isCode(String text) {
  final words = normalizeArabic(text).split(_spaces);
  return words.every(_hasDigit.hasMatch);
}

/// Whether all of [text], at least [min] characters, is in [joined].
bool _printed(String text, Set<String> joined, {required int min}) {
  final compact = _compact(text);
  return compact.length >= min && joined.contains(compact);
}

/// How much of [name] is on the box. [whole]: all of it was found.
double _nameScore(
  String name,
  String? brand,
  Set<String> tokens, {
  bool whole = false,
  bool exactCodes = false,
}) {
  final words = ocrTokens(name)
      .where((w) => w.length >= 2 && _latin.hasMatch(w))
      .toSet();
  if (words.isEmpty && !whole) return 0;
  var total = 0;
  var matched = 0;
  var telling = false;
  for (final w in words) {
    final weight = math.min(w.length, 6);
    total += weight;
    if (_found(w, tokens, exact: exactCodes && _hasDigit.hasMatch(w))) {
      matched += weight;
      if (w.length >= 4 || (w.length >= 3 && _hasDigit.hasMatch(w))) {
        telling = true;
      }
    }
  }
  if (!telling && !whole) return 0;
  final brandWords = brand == null
      ? const <String>[]
      : ocrTokens(brand).where(_latin.hasMatch).toList();
  final brandHit =
      brandWords.isNotEmpty && brandWords.every((w) => _found(w, tokens));
  return .75 * (whole ? 1 : matched / total) + (brandHit ? .15 : 0);
}

bool _found(String word, Set<String> tokens, {bool exact = false}) {
  if (tokens.contains(word)) return true;
  if (exact || word.length < 5) return false;
  return tokens.any((t) => withinOneEdit(word, t));
}
