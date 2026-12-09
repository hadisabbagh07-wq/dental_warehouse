import 'package:dental_warehouse/core/data/models/page_meta_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_list_response_model.freezed.dart';
part 'product_list_response_model.g.dart';

/// Response of `GET /products`: `{ "data": [product], "meta": {...} }`.
@freezed
abstract class ProductListResponseModel with _$ProductListResponseModel {
  const factory({
    required List<ProductResponseModel> data,
    required PageMetaModel meta,
  }) = _ProductListResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$ProductListResponseModelFromJson(json);

  /// Throws `InvalidDataException` for a bad page or product.
  ProductPageModel toPage() {
    meta.check();
    return ProductPageModel(
      products: [for (final p in data) p.toProduct()],
      page: meta.currentPage,
      hasMore: meta.hasMore,
      total: meta.total,
    );
  }
}
