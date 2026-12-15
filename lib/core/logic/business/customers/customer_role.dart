import 'package:freezed_annotation/freezed_annotation.dart';

/// A customer's role, with the exact Laravel values (docs/api_contract.md).
/// It picks the price the customer pays (`tierForCustomer`).
@JsonEnum()
enum CustomerRole { student, doctor, pharmacist, public }
