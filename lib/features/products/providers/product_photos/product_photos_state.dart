import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_photos_state.freezed.dart';

/// The photos of a saved product (admin).
@freezed
sealed class ProductPhotosState with _$ProductPhotosState {
  const factory loading() = ProductPhotosLoading;

  /// The product does not exist or is inactive.
  const factory notFound() = ProductPhotosNotFound;

  const factory failure(ApiError error) = ProductPhotosFailure;

  /// [product] as the server has it. [busy]: a change is being saved.
  /// [pickError]: a `PhotoError` code (camera refused, too many photos).
  /// [error]: the last change was not saved.
  const factory ready({
    required ProductModel product,
    @Default(false) bool busy,
    String? pickError,
    ApiError? error,
  }) = ProductPhotosReady;
}
