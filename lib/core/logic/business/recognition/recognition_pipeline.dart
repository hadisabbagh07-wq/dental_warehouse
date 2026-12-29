import 'dart:async';
import 'dart:math' as math;

import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:meta/meta.dart';

/// The merged answer: at most `maxResults` candidates, best first, and
/// the sources that failed (for the offline / partial-result notice).
@immutable
final class RecognitionResult {
  const new({
    required this.candidates,
    required this.failed,
    required this.ran,
  });

  final List<RankedCandidate> candidates;
  final Set<RecognitionSource> failed;

  /// Every source that was asked.
  final Set<RecognitionSource> ran;

  bool get isEmpty => candidates.isEmpty;

  /// Nothing could be tried at all: show the error state, not "no match".
  bool get allFailed => failed.isNotEmpty && failed.length == ran.length;
}

/// Runs every [ProductRecognizer] at once and merges their guesses per
/// product. The merged score is the best single score plus
/// [agreementBonus] for each extra source naming the same product,
/// capped at 1. Candidates under [minScore] are dropped, the best
/// [maxResults] are kept. Ties: more sources first, then lower id (stable
/// order for the list and for tests).
///
/// The worker always confirms a candidate; nothing here adds a product.
final class RecognitionPipeline {
  new(
    List<ProductRecognizer> recognizers, {
    this.maxResults = 5,
    this.minScore = .25,
    this.agreementBonus = .1,
    this.timeout = const Duration(seconds: 15),
  }) : recognizers = List.unmodifiable(recognizers) {
    if (recognizers.isEmpty) {
      throw ArgumentError.value(recognizers, 'recognizers', 'empty');
    }
    if (maxResults < 1) {
      throw ArgumentError.value(maxResults, 'maxResults', 'must be >= 1');
    }
  }

  final List<ProductRecognizer> recognizers;
  final int maxResults;
  final double minScore;
  final double agreementBonus;

  /// Per recognizer; a slow one counts as failed.
  final Duration timeout;

  Future<RecognitionResult> run(CapturedImage image) async {
    final answers = await Future.wait([
      for (final r in recognizers) _ask(r, image),
    ]);
    final failed = <RecognitionSource>{};
    final best = <int, Map<RecognitionSource, double>>{};
    final units = <int, int>{};
    for (final (source, candidates) in answers) {
      if (candidates == null) {
        failed.add(source);
        continue;
      }
      for (final c in candidates) {
        final score = c.score.clamp(0.0, 1.0);
        if (c.unitId case final unit?) units[c.productId] ??= unit;
        final bySource = best.putIfAbsent(c.productId, () => {});
        bySource[source] = math.max(bySource[source] ?? 0, score);
      }
    }
    final ranked =
        [
          for (final MapEntry(key: id, value: bySource) in best.entries)
            RankedCandidate(
              productId: id,
              score: _round(
                math.min(
                  1,
                  bySource.values.reduce(math.max) +
                      agreementBonus * (bySource.length - 1),
                ),
              ),
              sources: Set.unmodifiable(bySource.keys),
              unitId: units[id],
            ),
        ].where((c) => c.score >= minScore).toList()..sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          if (byScore != 0) return byScore;
          final bySources = b.sources.length.compareTo(a.sources.length);
          if (bySources != 0) return bySources;
          return a.productId.compareTo(b.productId);
        });
    return RecognitionResult(
      candidates: List.unmodifiable(ranked.take(maxResults)),
      failed: Set.unmodifiable(failed),
      ran: Set.unmodifiable({for (final r in recognizers) r.source}),
    );
  }

  /// To 3 decimals, so .5 + .1 ties with .6 as a person expects.
  static double _round(num score) => (score * 1000).round() / 1000;

  Future<(RecognitionSource, List<RecognitionCandidate>?)> _ask(
    ProductRecognizer recognizer,
    CapturedImage image,
  ) async {
    try {
      final found = await recognizer.recognize(image).timeout(timeout);
      return (recognizer.source, found);
    } on Object {
      return (recognizer.source, null);
    }
  }
}
