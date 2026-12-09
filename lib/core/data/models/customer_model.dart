import 'package:dental_warehouse/core/logic/business/customers/credit_limit.dart';
import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

export 'package:dental_warehouse/core/logic/business/customers/credit_limit.dart';
export 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';

part 'customer_model.freezed.dart';

/// A customer's server id.
extension type const CustomerId(int value);

/// A customer of the warehouse, as the app uses it. Shared because the
/// customers screens and the invoice flow (customer picker, inline add)
/// both use it. Built from the API's `CustomerResponseModel`, which
/// validates the wire data first.
@freezed
abstract class CustomerModel with _$CustomerModel {
  const factory({
    required CustomerId id,
    required String name,
    required CustomerType type,
    required String phone,
    String? phone2,

    /// City and address, free text.
    String? address,

    /// Clinic name for clinics and dentists, university for students.
    String? organization,
    String? notes,

    /// `null` when the user may not see it (no `Permission.viewDebts`);
    /// the server leaves it out of the response for those users.
    CreditLimit? creditLimit,
  }) = _CustomerModel;
}
