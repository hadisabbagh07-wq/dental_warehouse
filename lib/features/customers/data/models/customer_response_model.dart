import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/customers/data/models/credit_limit_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_response_model.freezed.dart';
part 'customer_response_model.g.dart';

/// The `customer` object of the API, as sent (docs/api_contract.md).
@freezed
abstract class CustomerResponseModel with _$CustomerResponseModel {
  const factory({
    required int id,
    required String name,
    required String type,
    required String phone,
    String? phone2,
    String? address,
    String? organization,
    String? notes,
    @JsonKey(name: 'credit_limit') CreditLimitResponseModel? creditLimit,
  }) = _CustomerResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$CustomerResponseModelFromJson(json);

  factory fromCustomer(CustomerModel c) => CustomerResponseModel(
    id: c.id.value,
    name: c.name,
    type: c.type.name,
    phone: c.phone,
    phone2: c.phone2,
    address: c.address,
    organization: c.organization,
    notes: c.notes,
    creditLimit: c.creditLimit == null
        ? null
        : CreditLimitResponseModel.fromCreditLimit(c.creditLimit!),
  );

  /// Validates at the boundary. Throws [InvalidDataException] for values
  /// the app cannot trust (`ErrorHandler.guard` turns it into an
  /// `ApiError`).
  CustomerModel toCustomer() {
    final parsedType = CustomerType.values
        .where((t) => t.name == type)
        .firstOrNull;
    if (parsedType == null) {
      throw InvalidDataException('unknown customer type "$type"');
    }
    if (id <= 0) throw const InvalidDataException('customer id must be > 0');
    if (name.trim().isEmpty || phone.trim().isEmpty) {
      throw const InvalidDataException('customer name and phone required');
    }
    return CustomerModel(
      id: CustomerId(id),
      name: name,
      type: parsedType,
      phone: phone,
      phone2: phone2,
      address: address,
      organization: organization,
      notes: notes,
      creditLimit: creditLimit?.toCreditLimit(),
    );
  }
}
