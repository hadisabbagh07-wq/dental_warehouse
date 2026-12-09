import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/customer_page_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// List, search, open, add and edit customers: every role with
/// `manageCustomers` (CLAUDE.md v2 section 4, Interface Segregation).
///
/// Two implementations honor the same contract (shared tests):
/// `CustomersRepoImpl` (Retrofit) and `FakeCustomersRepo` (in memory).
/// Never throws. The server checks permissions; a missing one is an
/// [ApiErrorType.permission] error.
abstract interface class CustomersRepo {
  /// [query] (trimmed) matches name, phone or organization. Pages start
  /// at 1.
  Future<ApiResult<CustomerPageModel>> list({String query = '', int page = 1});

  /// [ApiErrorType.notFound] when the customer does not exist.
  Future<ApiResult<CustomerModel>> get(CustomerId id);

  /// [draft] is already validated (`CustomerDraft.validate`).
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft);
  Future<ApiResult<CustomerModel>> update(CustomerId id, CustomerDraft draft);
}

/// Admin-only customer actions: credit limits (`editCreditLimit`) and
/// delete (`deleteCustomer`). Worker cubits never depend on it.
abstract interface class CustomerAdminRepo {
  /// An invalid [limit] (negative, wrong currency) is an
  /// [ApiErrorType.validation] error and is never sent.
  Future<ApiResult<CustomerModel>> setCreditLimit(
    CustomerId id,
    CreditLimit limit,
  );

  Future<ApiResult<void>> delete(CustomerId id);
}

/// Checks [limit] locally, so a bad value never reaches the server. Shared
/// by both implementations.
ApiError? creditLimitError(CreditLimit limit) =>
    switch (CreditLimit.validate(usd: limit.usd, syp: limit.syp)) {
      Valid() => null,
      Invalid(:final fieldErrors) => ApiError(
        ApiErrorType.validation,
        fieldErrors: fieldErrors,
      ),
    };
