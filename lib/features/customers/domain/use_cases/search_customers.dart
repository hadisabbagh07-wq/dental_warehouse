import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';

/// Lists customers matching a search text.
final class SearchCustomers {
  const new(this._reader);

  final CustomerReader _reader;

  Future<Result<CustomerPage>> call({String query = '', int page = 1}) =>
      _reader.list(query: query.trim(), page: page);
}
