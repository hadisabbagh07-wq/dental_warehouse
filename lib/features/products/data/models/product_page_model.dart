import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_page_model.freezed.dart';

/// One page of catalog results.
@freezed
abstract class ProductPageModel with _$ProductPageModel {
  const factory({
    required List<ProductModel> products,
    required int page,
    required bool hasMore,

    /// Every product matching the query, across pages; null when the
    /// server did not say.
    int? total,

    /// Set when the page was served from the device cache because the
    /// network failed: when that data was saved. The screen says so.
    DateTime? cachedAt,
  }) = _ProductPageModel;
}
