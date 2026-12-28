import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_details_state.freezed.dart';

/// State of the product details page.
@freezed
sealed class ProductDetailsState with _$ProductDetailsState {
  const factory initial() = ProductDetailsInitial;

  const factory loading() = ProductDetailsLoading;

  /// [connected]: whether the device has a network. Without one the product
  /// may come from the device, and nothing can be changed.
  const factory success({
    required ProductModel product,
    @Default(true) bool connected,
  }) = ProductDetailsSuccess;

  /// The product does not exist or is inactive (`product_not_found`).
  const factory notFound() = ProductDetailsNotFound;

  const factory failure(ApiError error) = ProductDetailsFailure;
}
