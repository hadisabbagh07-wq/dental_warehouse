import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/customer_page_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/customers/data/requests/credit_limit_request.dart';
import 'package:dental_warehouse/features/customers/data/requests/customer_request.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/web_services/customers_web_services.dart';

/// [CustomersRepo] and [CustomerAdminRepo] over the Laravel endpoints in
/// docs/api_contract.md.
final class CustomersRepoImpl implements CustomersRepo, CustomerAdminRepo {
  new(this._api);

  final CustomersWebServices _api;

  @override
  Future<ApiResult<CustomerPageModel>> list({String query = '', int page = 1}) {
    final q = query.trim();
    return ErrorHandler.guard(
      () async => (await _api.list(q.isEmpty ? null : q, page)).toPage(),
    );
  }

  @override
  Future<ApiResult<CustomerModel>> get(CustomerId id) => ErrorHandler.guard(
    () async => (await _api.get(id.value)).data.toCustomer(),
  );

  @override
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft) =>
      ErrorHandler.guard(
        () async =>
            (await _api.create(CustomerRequest.fromDraft(draft))).data
                .toCustomer(),
      );

  @override
  Future<ApiResult<CustomerModel>> update(CustomerId id, CustomerDraft draft) =>
      ErrorHandler.guard(
        () async => (await _api.update(
          id.value,
          CustomerRequest.fromDraft(draft),
        )).data.toCustomer(),
      );

  @override
  Future<ApiResult<CustomerModel>> setCreditLimit(
    CustomerId id,
    CreditLimit limit,
  ) async {
    if (creditLimitError(limit) case final error?) return Failure(error);
    return await ErrorHandler.guard(
      () async => (await _api.setCreditLimit(
        id.value,
        CreditLimitRequest.fromCreditLimit(limit),
      )).data.toCustomer(),
    );
  }

  @override
  Future<ApiResult<void>> delete(CustomerId id) =>
      ErrorHandler.guard(() => _api.delete(id.value));
}
