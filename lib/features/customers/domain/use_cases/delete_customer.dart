import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';

/// Deletes a customer (Admin).
final class DeleteCustomer {
  const new(this._deleter);

  final CustomerDeleter _deleter;

  Future<Result<void>> call(CustomerId id) => _deleter.delete(id);
}
