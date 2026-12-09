import 'package:dental_warehouse/features/products/data/models/product_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_envelope_model.freezed.dart';
part 'product_envelope_model.g.dart';

/// Response of `GET /products/{id}`: `{ "data": product }`.
@freezed
abstract class ProductEnvelopeModel with _$ProductEnvelopeModel {
  const factory({required ProductResponseModel data}) = _ProductEnvelopeModel;

  factory fromJson(Map<String, Object?> json) =>
      _$ProductEnvelopeModelFromJson(json);
}
