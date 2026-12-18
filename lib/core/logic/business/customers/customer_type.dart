import 'package:freezed_annotation/freezed_annotation.dart';

/// A customer's type, with the target Laravel values of `customer.type`
/// (docs/api_contract.md "Target: customer type and line prices"). With
/// the product's main category it picks the price of each sale line
/// (`defaultPriceTier`). Display order: طبيب، طالب، صيدلي، مخبر، عموم.
@JsonEnum()
enum CustomerType { doctor, student, pharmacist, lab, public }
