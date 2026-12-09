import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_details_state.freezed.dart';

/// State of the product details page.
@freezed
sealed class ProductDetailsState with _$ProductDetailsState {
  const factory initial() = ProductDetailsInitial;

  const factory loading() = ProductDetailsLoading;

  /// [category] and [brand] are null when their names could not be loaded
  /// (the product still shows) or the product has no brand.
  ///
  /// [costVisible]: the Admin revealed the cost price. Always false at
  /// first, and reset whenever the page is left, so a customer looking at
  /// the screen does not see it by accident.
  const factory success({
    required ProductModel product,
    CategoryModel? category,
    BrandModel? brand,
    @Default(false) bool costVisible,
  }) = ProductDetailsSuccess;

  /// The product does not exist (deleted, or a bad link).
  const factory notFound() = ProductDetailsNotFound;

  const factory failure(ApiError error) = ProductDetailsFailure;
}
