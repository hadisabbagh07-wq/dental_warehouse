import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:json_annotation/json_annotation.dart';

part 'customer_request.g.dart';

/// Body of `POST /customers` and `PATCH /customers/{id}`. Built from a
/// validated [CustomerDraft] only. Blank optional fields are sent as
/// `null`, so an edit can clear them.
@JsonSerializable(createFactory: false, includeIfNull: true)
final class CustomerRequest {
  new({
    required this.name,
    required this.type,
    required this.phone,
    this.phone2,
    this.address,
    this.organization,
    this.notes,
  });

  factory fromDraft(CustomerDraft d) => CustomerRequest(
    name: d.name,
    type: d.type.name,
    phone: d.phone,
    phone2: d.phone2,
    address: d.address,
    organization: d.organization,
    notes: d.notes,
  );

  final String name;
  final String type;
  final String phone;
  final String? phone2;
  final String? address;
  final String? organization;
  final String? notes;

  Map<String, Object?> toJson() => _$CustomerRequestToJson(this);
}
