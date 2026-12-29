import 'package:dental_warehouse/core/data/models/product_unit_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'identification_model.g.dart';

/// `POST /products/identify` answer (docs/api_contract.md). Only
/// [matches] is used: the worker confirms one of them; `product` and
/// `candidates` are not read.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
final class IdentificationModel {
  const new({
    required this.found,
    this.method,
    this.reason,
    this.matches = const [],
    this.matchedUnit,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$IdentificationModelFromJson(json);

  final bool found;

  /// `barcode | image`.
  final String? method;
  final String? reason;
  final List<IdentifyMatchModel> matches;

  /// The unit whose barcode is on the photo; it belongs to the best match.
  final ProductUnitModel? matchedUnit;

  /// At most this many candidates are shown.
  static const max = 5;

  /// The matches as candidates: best first, one per product, at most
  /// [max]; bad ids are skipped and confidence is kept within 0..1.
  List<RecognitionCandidate> ranked() {
    final best = <int, RecognitionCandidate>{};
    for (final m in matches) {
      if (m.productId <= 0 || !m.confidence.isFinite) continue;
      final c = RecognitionCandidate(
        productId: m.productId,
        score: m.confidence.clamp(0, 1).toDouble(),
        source: RecognitionSource.similarity,
        reason: reason,
      );
      final seen = best[c.productId];
      if (seen == null || c.score > seen.score) best[c.productId] = c;
    }
    final list = best.values.toList()
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0 ? byScore : a.productId.compareTo(b.productId);
      });
    if (matchedUnit?.id case final unitId? when list.isNotEmpty) {
      list.first = list.first.inUnit(unitId);
    }
    return List.unmodifiable(list.take(max));
  }
}

/// One ranked match. The rest of the row (name, prices…) is loaded from
/// the catalog by [productId].
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
final class IdentifyMatchModel {
  const new({required this.productId, required this.confidence, this.rank});

  factory fromJson(Map<String, Object?> json) =>
      _$IdentifyMatchModelFromJson(json);

  final int productId;
  final double confidence;
  final int? rank;
}
