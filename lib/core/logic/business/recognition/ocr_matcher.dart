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
  });

  final int productId;
  final String name;
  final String sku;
  final String? brand;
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
    final name = _nameScore(entry, tokenSet);
    final score = math.max(skuHit ? skuScore : 0.0, name);
    if (score >= minScore) {
      found.add(
        RecognitionCandidate(
          productId: entry.productId,
          score: (score * 1000).round() / 1000,
          source: RecognitionSource.ocr,
          reason: skuHit ? 'sku' : 'name',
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

String _compact(String text) => ocrTokens(text).join();

double _nameScore(OcrCatalogEntry entry, Set<String> tokens) {
  final words = ocrTokens(entry.name)
      .where((w) => w.length >= 2 && _latin.hasMatch(w))
      .toSet();
  if (words.isEmpty) return 0;
  var total = 0;
  var matched = 0;
  var telling = false;
  for (final w in words) {
    final weight = math.min(w.length, 6);
    total += weight;
    if (_found(w, tokens)) {
      matched += weight;
      if (w.length >= 4 || (w.length >= 3 && _hasDigit.hasMatch(w))) {
        telling = true;
      }
    }
  }
  if (!telling) return 0;
  final brand = entry.brand;
  final brandWords = brand == null
      ? const <String>[]
      : ocrTokens(brand).where(_latin.hasMatch).toList();
  final brandHit =
      brandWords.isNotEmpty && brandWords.every((w) => _found(w, tokens));
  return .75 * matched / total + (brandHit ? .15 : 0);
}

bool _found(String word, Set<String> tokens) {
  if (tokens.contains(word)) return true;
  if (word.length < 5) return false;
  return tokens.any((t) => withinOneEdit(word, t));
}
