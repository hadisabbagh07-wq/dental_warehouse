import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_dto.freezed.dart';
part 'customer_dto.g.dart';

/// `credit_limit` object; the server sends it only to users with
/// `view_debts`.
@freezed
abstract class CreditLimitDto with _$CreditLimitDto {
  const factory({@JsonKey(name: 'usd_cents') int? usdCents, int? syp}) =
      _CreditLimitDto;

  const new _();

  factory fromJson(Map<String, Object?> json) => _$CreditLimitDtoFromJson(json);

  factory fromDomain(CreditLimit limit) => CreditLimitDto(
    usdCents: limit.usd?.minorUnits,
    syp: limit.syp?.minorUnits,
  );

  CreditLimit toDomain() {
    if ((usdCents ?? 0) < 0 || (syp ?? 0) < 0) {
      throw const DtoValidationException('negative credit limit');
    }
    return CreditLimit(
      usd: usdCents == null ? null : Money.usdCents(usdCents!),
      syp: syp == null ? null : Money.syp(syp!),
    );
  }
}

/// The `customer` object of the API.
@freezed
abstract class CustomerDto with _$CustomerDto {
  const factory({
    required int id,
    required String name,
    required String type,
    required String phone,
    String? phone2,
    String? address,
    String? organization,
    String? notes,
    @JsonKey(name: 'credit_limit') CreditLimitDto? creditLimit,
  }) = _CustomerDto;

  const new _();

  factory fromJson(Map<String, Object?> json) => _$CustomerDtoFromJson(json);

  factory fromDomain(Customer c) => CustomerDto(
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
        : CreditLimitDto.fromDomain(c.creditLimit!),
  );

  /// Throws [DtoValidationException] for values the app cannot trust.
  Customer toDomain() {
    final parsedType = CustomerType.values
        .where((t) => t.name == type)
        .firstOrNull;
    if (parsedType == null) {
      throw DtoValidationException('unknown customer type "$type"');
    }
    if (id <= 0) throw const DtoValidationException('customer id must be > 0');
    if (name.trim().isEmpty || phone.trim().isEmpty) {
      throw const DtoValidationException('customer name and phone required');
    }
    return Customer(
      id: CustomerId(id),
      name: name,
      type: parsedType,
      phone: phone,
      phone2: phone2,
      address: address,
      organization: organization,
      notes: notes,
      creditLimit: creditLimit?.toDomain(),
    );
  }
}

/// Request body for `POST /customers` and `PATCH /customers/{id}`.
Map<String, Object?> customerDraftToJson(CustomerDraft d) => {
  'name': d.name,
  'type': d.type.name,
  'phone': d.phone,
  'phone2': d.phone2,
  'address': d.address,
  'organization': d.organization,
  'notes': d.notes,
};
