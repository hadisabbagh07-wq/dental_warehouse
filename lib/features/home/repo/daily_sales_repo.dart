import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';

/// Today's sales, as the server counts its day. An admin gets the total and
/// every seller; a worker only their own. Never cached: a figure from
/// earlier would read as today's.
abstract interface class DailySalesRepo {
  Future<ApiResult<DailySalesModel>> today();
}
