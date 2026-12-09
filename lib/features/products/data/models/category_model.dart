import 'package:freezed_annotation/freezed_annotation.dart';

part 'category_model.freezed.dart';

extension type const CategoryId(int value);

/// A product category. [tintIndex] picks the thumbnail colour pair.
@freezed
abstract class CategoryModel with _$CategoryModel {
  const factory({
    required CategoryId id,
    required String name,
    required int tintIndex,
  }) = _CategoryModel;
}
