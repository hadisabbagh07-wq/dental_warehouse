import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';

/// Purchase invoices (stock in), admin only: a worker gets `403
/// forbidden`. No amount the server sends here is ever read: purchases
/// carry costs, which the app never shows (CLAUDE.md section 1).
abstract interface class PurchasesRepo {
  /// Newest first; rows have no lines.
  Future<ApiResult<PageData<PurchaseModel>>> purchases(
    PurchasesQueryRequest query,
  );

  /// One purchase with its lines; `404 not_found` when it does not exist.
  Future<ApiResult<PurchaseModel>> purchase(int id);
}
