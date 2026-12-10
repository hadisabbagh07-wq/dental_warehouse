import 'package:meta/meta.dart';

/// Where a candidate came from (CLAUDE.md §4: one recognizer per source).
enum RecognitionSource {
  /// A barcode found in the photo, looked up on the device.
  barcode,

  /// Text read on the device, matched against the catalog.
  ocr,

  /// The server's image similarity (`POST /products/recognize`).
  similarity,
}

/// One recognizer's guess: [score] from 0 (no idea) to 1 (certain).
@immutable
final class RecognitionCandidate {
  const new({
    required this.productId,
    required this.score,
    required this.source,
    this.reason,
  });

  final int productId;
  final double score;
  final RecognitionSource source;

  /// Why, in the source's words (server text or matched words), for logs
  /// and tests; never shown as a number to the worker.
  final String? reason;

  @override
  bool operator ==(Object other) =>
      other is RecognitionCandidate &&
      other.productId == productId &&
      other.score == score &&
      other.source == source &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(productId, score, source, reason);

  @override
  String toString() =>
      'RecognitionCandidate($productId, $score, ${source.name})';
}

/// How sure the app is, shown as a word (عالية / متوسطة / منخفضة), never
/// as a percentage. The worker always confirms, whatever the confidence.
enum RecognitionConfidence { high, medium, low }

RecognitionConfidence confidenceOf(double score) => switch (score) {
  >= .8 => RecognitionConfidence.high,
  >= .5 => RecognitionConfidence.medium,
  _ => RecognitionConfidence.low,
};

/// A product after merging every source, as the candidates list shows it.
@immutable
final class RankedCandidate {
  const new({
    required this.productId,
    required this.score,
    required this.sources,
  });

  final int productId;
  final double score;
  final Set<RecognitionSource> sources;

  RecognitionConfidence get confidence => confidenceOf(score);

  @override
  bool operator ==(Object other) =>
      other is RankedCandidate &&
      other.productId == productId &&
      other.score == score &&
      other.sources.length == sources.length &&
      other.sources.containsAll(sources);

  @override
  int get hashCode =>
      Object.hash(productId, score, Object.hashAllUnordered(sources));

  @override
  String toString() => 'RankedCandidate($productId, $score, $sources)';
}
