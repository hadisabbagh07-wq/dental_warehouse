import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:json_annotation/json_annotation.dart';

part 'customer_request.g.dart';

/// Body of `POST /customers` and `PUT /customers/{id}`. Built from a
/// validated [CustomerDraft] only. Blank optional fields are sent as
/// `null`, so an edit can clear them.
@JsonSerializable(
  createFactory: false,
  includeIfNull: true,
  fieldRename: FieldRename.snake,
)
final class CustomerRequest {
  new({
    required this.name,
    required this.phone,
    this.shopName,
    this.address,
    this.notes,
  });

  factory fromDraft(CustomerDraft d) => CustomerRequest(
    name: d.name,
    phone: d.phone,
    shopName: d.shopName,
    address: d.address,
    notes: d.notes,
  );

  final String name;

  /// The server keeps a price tier on every customer. The app always sends
  /// `first` and never shows it: the seller picks the price on each sale
  /// (docs/api_contract.md "Customer").
  final PriceTier priceTier = PriceTier.first;
  final String? shopName;
  final String phone;
  final String? address;
  final String? notes;

  Map<String, Object?> toJson() => _$CustomerRequestToJson(this);
}
