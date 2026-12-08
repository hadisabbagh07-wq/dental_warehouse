import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';

/// Validates a new customer's basic data, then saves it.
final class AddCustomer {
  const new(this._writer);

  final CustomerWriter _writer;

  Future<Result<Customer>> call({
    required String name,
    required CustomerType? type,
    required String phone,
    String phone2 = '',
    String address = '',
    String organization = '',
    String notes = '',
  }) {
    final draft = CustomerDraft.validate(
      name: name,
      type: type,
      phone: phone,
      phone2: phone2,
      address: address,
      organization: organization,
      notes: notes,
    );
    return switch (draft) {
      Success(:final value) => _writer.create(value),
      Err(:final failure) => Future.syncValue(Err(failure)),
    };
  }
}
