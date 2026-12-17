import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// List, search, open, add and edit customers: every role with
/// `manageCustomers` (CLAUDE.md v2 section 4, Interface Segregation).
///
/// Two implementations honor the same contract (shared tests):
/// `CustomersRepoImpl` (Retrofit) and `FakeCustomersRepo` (in memory).
/// Never throws. The server checks permissions; a missing one is an
/// [ApiErrorType.permission] error (Laravel answers `403` to a worker's
/// `PUT` today, ADR-0005).
abstract interface class CustomersRepo {
  /// [query] (trimmed) matches name, shop name or phone; [priceTier] filters.
  /// Pages start at 1.
  Future<ApiResult<PageData<CustomerModel>>> list({
    String query = '',
    PriceTier? priceTier,
    int page = 1,
  });

  /// [ApiErrorType.notFound] when the customer does not exist.
  Future<ApiResult<CustomerModel>> get(CustomerId id);

  /// [draft] is already validated (`CustomerDraft.validate`).
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft);
  Future<ApiResult<CustomerModel>> update(CustomerId id, CustomerDraft draft);
}

/// Admin-only customer actions: delete (`deleteCustomer`). Worker cubits
/// never depend on it.
abstract interface class CustomerAdminRepo {
  Future<ApiResult<void>> delete(CustomerId id);
}
