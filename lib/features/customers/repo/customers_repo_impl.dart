import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/customers/data/requests/customer_request.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/web_services/customers_web_services.dart';

/// [CustomersRepo] and [CustomerAdminRepo] over the Laravel endpoints in
/// docs/api_contract.md. Every customer is validated at the boundary.
final class CustomersRepoImpl implements CustomersRepo, CustomerAdminRepo {
  new(this._api);

  final CustomersWebServices _api;

  @override
  Future<ApiResult<PageData<CustomerModel>>> list({
    String query = '',
    PriceTier? priceTier,
    int page = 1,
  }) {
    final q = query.trim();
    return _checked(
      apiCall(
        () => _api.list(
          search: q.isEmpty ? null : q,
          priceTier: priceTier?.name,
          page: page,
        ),
      ),
      (data) {
        for (final c in data.items) {
          c.validate();
        }
      },
    );
  }

  @override
  Future<ApiResult<CustomerModel>> get(CustomerId id) =>
      _one(() => _api.get(id.value));

  @override
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft) =>
      _one(() => _api.create(CustomerRequest.fromDraft(draft)));

  @override
  Future<ApiResult<CustomerModel>> update(CustomerId id, CustomerDraft draft) =>
      _one(() => _api.update(id.value, CustomerRequest.fromDraft(draft)));

  @override
  Future<ApiResult<void>> delete(CustomerId id) =>
      apiCallNoData(() => _api.delete(id.value));

  Future<ApiResult<CustomerModel>> _one(
    Future<BaseResponse<CustomerModel>> Function() call,
  ) => _checked(apiCall(call), (c) => c.validate());

  static Future<ApiResult<T>> _checked<T>(
    Future<ApiResult<T>> result,
    void Function(T data) validate,
  ) async => switch (await result) {
    Success(:final data) => await ErrorHandler.guard(() async {
      validate(data);
      return data;
    }),
    final Failure<T> failure => failure,
  };
}
