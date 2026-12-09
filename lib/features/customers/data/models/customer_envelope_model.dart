import 'package:dental_warehouse/features/customers/data/models/customer_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_envelope_model.freezed.dart';
part 'customer_envelope_model.g.dart';

/// Response of the single-customer endpoints: `{ "data": customer }`.
@freezed
abstract class CustomerEnvelopeModel with _$CustomerEnvelopeModel {
  const factory({required CustomerResponseModel data}) = _CustomerEnvelopeModel;

  factory fromJson(Map<String, Object?> json) =>
      _$CustomerEnvelopeModelFromJson(json);
}
