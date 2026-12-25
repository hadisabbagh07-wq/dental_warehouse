import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/home/web_services/daily_sales_web_services.dart';

/// [DailySalesRepo] over `GET /reports/daily-sales`.
final class DailySalesRepoImpl implements DailySalesRepo {
  new(this._api);

  final DailySalesWebServices _api;

  @override
  Future<ApiResult<DailySalesModel>> today() => apiCall(_api.today);
}
