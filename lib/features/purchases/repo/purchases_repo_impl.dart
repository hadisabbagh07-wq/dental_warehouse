import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/web_services/purchases_web_services.dart';

/// [PurchasesRepo] over the Laravel endpoints. Nothing is cached.
final class PurchasesRepoImpl implements PurchasesRepo {
  new(this._api);

  final PurchasesWebServices _api;

  @override
  Future<ApiResult<PageData<PurchaseModel>>> purchases(
    PurchasesQueryRequest query,
  ) => apiCall(() => _api.purchases(query.toJson()));

  @override
  Future<ApiResult<PurchaseModel>> purchase(int id) =>
      apiCall(() => _api.purchase(id));

  @override
  Future<ApiResult<PurchaseModel>> create(PurchaseRequest request) =>
      apiCall(() => _api.create(request.toJson()));
}
