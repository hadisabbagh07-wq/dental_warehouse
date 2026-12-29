import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:meta/meta.dart';

/// One product the photo may show, for the worker to confirm.
@immutable
final class PhotoCandidateModel {
  const new({
    required this.product,
    required this.score,
    required this.sources,
  });

  final ProductModel product;

  /// 0..1, from `RecognitionPipeline`.
  final double score;
  final Set<RecognitionSource> sources;

  RecognitionConfidence get confidence => confidenceOf(score);

  @override
  bool operator ==(Object other) =>
      other is PhotoCandidateModel &&
      other.product == product &&
      other.score == score &&
      other.sources.length == sources.length &&
      other.sources.containsAll(sources);

  @override
  int get hashCode =>
      Object.hash(product, score, Object.hashAllUnordered(sources));
}

/// What `/scan/photo` returns when it closes. Closing without a choice
/// returns null.
@immutable
final class PhotoOutcomeModel {
  const new({this.product, this.searchByName = false, this.lines = const []});

  /// The product the worker confirmed.
  final ProductModel? product;

  /// The worker chose "بحث بالاسم".
  final bool searchByName;

  /// With [searchByName]: the lines read from the photo, to link to the
  /// product the user finds.
  final List<String> lines;
}
