import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

export 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart'
    show PriceTier;

part 'customer_model.g.dart';

/// A customer's server id.
extension type const CustomerId(int value);

/// JSON `id` (an int) to [CustomerId] and back.
final class CustomerIdConverter implements JsonConverter<CustomerId, int> {
  const new();

  @override
  CustomerId fromJson(int json) => CustomerId(json);

  @override
  int toJson(CustomerId object) => object.value;
}

/// The `customer` object of the API, as sent (docs/api_contract.md).
/// Shared because the customers screens and the sale (customer picker,
/// inline add) both use it. No credit limit: Laravel has none.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class CustomerModel {
  const new({
    required this.id,
    required this.name,
    required this.priceTier,
    required this.phone,
    this.priceTierLabel,
    this.shopName,
    this.address,
    this.notes,
    this.createdAt,
  });

  factory fromJson(Map<String, Object?> json) => _$CustomerModelFromJson(json);

  @CustomerIdConverter()
  final CustomerId id;
  final String name;

  /// The price the customer pays by default (`first | second`); a new
  /// sale starts on it.
  final PriceTier priceTier;

  /// The server's Arabic name of [priceTier], shown when sent.
  final String? priceTierLabel;
  final String? shopName;
  final String phone;
  final String? address;
  final String? notes;
  final DateTime? createdAt;

  Map<String, Object?> toJson() => _$CustomerModelToJson(this);

  /// Checks the values the app relies on. Throws [InvalidDataException]
  /// (an unknown `ApiError` through `ErrorHandler.guard`) for a bad id or
  /// a blank name or phone.
  void validate() {
    if (id.value <= 0) {
      throw InvalidDataException('customer id ${id.value} must be > 0');
    }
    if (name.trim().isEmpty || phone.trim().isEmpty) {
      throw InvalidDataException('customer ${id.value} needs a name and phone');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CustomerModel &&
      other.id == id &&
      other.name == name &&
      other.priceTier == priceTier &&
      other.priceTierLabel == priceTierLabel &&
      other.shopName == shopName &&
      other.phone == phone &&
      other.address == address &&
      other.notes == notes &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    priceTier,
    priceTierLabel,
    shopName,
    phone,
    address,
    notes,
    createdAt,
  );

  @override
  String toString() => 'CustomerModel(${id.value}, $name, ${priceTier.name})';
}
