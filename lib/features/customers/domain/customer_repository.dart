import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';

/// List, search and open customers. Every role.
abstract interface class CustomerReader {
  /// [query] matches name, phone or organization. Pages start at 1.
  Future<Result<CustomerPage>> list({String query = '', int page = 1});

  /// `NotFoundFailure` when the customer does not exist.
  Future<Result<Customer>> get(CustomerId id);
}

/// Add and edit basic data. Every role with `manageCustomers`.
abstract interface class CustomerWriter {
  Future<Result<Customer>> create(CustomerDraft draft);
  Future<Result<Customer>> update(CustomerId id, CustomerDraft draft);
}

/// Change a credit limit. `PermissionFailure` without `editCreditLimit`.
abstract interface class CreditLimitWriter {
  Future<Result<Customer>> setCreditLimit(CustomerId id, CreditLimit limit);
}

/// Delete a customer. `PermissionFailure` without `deleteCustomer`.
abstract interface class CustomerDeleter {
  Future<Result<void>> delete(CustomerId id);
}

/// One implementation (fake or API) serves every capability; callers
/// depend only on the interface they need.
abstract interface class CustomerRepository
    implements
        CustomerReader,
        CustomerWriter,
        CreditLimitWriter,
        CustomerDeleter;
