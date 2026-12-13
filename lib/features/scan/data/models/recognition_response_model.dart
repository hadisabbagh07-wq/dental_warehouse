import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';

/// `POST /products/recognize` answer (docs/api_contract.md):
/// `{ "candidates": [{ "product_id": 12, "score": 0.86, "reason": "…" }] }`.
///
/// Read by hand rather than generated, so one bad entry is skipped
/// instead of failing the whole answer, as the contract says.
final class RecognitionResponseModel {
  const new(this.candidates);

  /// Throws [InvalidDataException] when the body has no `candidates` list.
  factory fromJson(Map<String, Object?> json) {
    final raw = json['candidates'];
    if (raw is! List) {
      throw const InvalidDataException('recognize: candidates missing');
    }
    return RecognitionResponseModel([
      for (final entry in raw) ?_candidate(entry),
    ]);
  }

  /// At most [max], best first, sources set to similarity.
  final List<RecognitionCandidate> candidates;

  static const max = 5;

  static RecognitionCandidate? _candidate(Object? entry) {
    if (entry is! Map) return null;
    final id = entry['product_id'];
    final score = entry['score'];
    final reason = entry['reason'];
    if (id is! int || id <= 0) return null;
    if (score is! num || !score.isFinite) return null;
    return RecognitionCandidate(
      productId: id,
      score: score.toDouble().clamp(0, 1),
      source: RecognitionSource.similarity,
      reason: reason is String ? reason : null,
    );
  }

  /// The candidates the app uses: best first, one per product, at most
  /// [max].
  List<RecognitionCandidate> ranked() {
    final best = <int, RecognitionCandidate>{};
    for (final c in candidates) {
      final seen = best[c.productId];
      if (seen == null || c.score > seen.score) best[c.productId] = c;
    }
    final list = best.values.toList()
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0 ? byScore : a.productId.compareTo(b.productId);
      });
    return List.unmodifiable(list.take(max));
  }
}
