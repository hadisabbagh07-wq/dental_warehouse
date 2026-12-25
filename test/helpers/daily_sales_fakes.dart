import 'dart:async';

import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';

import 'api_fixtures.dart';

/// The v14 example of `GET /reports/daily-sales` for a role.
DailySalesModel dailySalesExample({required bool admin}) =>
    DailySalesModel.fromJson(
      apiData(
            '12_reports_super_admin/daily_sales_all_roles__'
            '${admin ? 'admin_every_seller' : 'worker_own_sales_only'}_200',
          )!
          as Map<String, Object?>,
    );

/// A day on which nothing was sold.
DailySalesModel noSales({required bool admin}) {
  final day = dailySalesExample(admin: admin);
  return DailySalesModel.fromJson({
    ...day.toJson(),
    'total': const {
      'invoices_count': 0,
      'units_sold': 0,
      'revenue': {'usd': 0, 'syp': 0},
    },
    'sellers': const <Object?>[],
  });
}

/// Answers [result]; while [gate] is set every call waits for it.
final class ScriptedDailySalesRepo implements DailySalesRepo {
  new(this.result);

  ApiResult<DailySalesModel> result;
  Completer<void>? gate;
  int calls = 0;

  @override
  Future<ApiResult<DailySalesModel>> today() async {
    calls++;
    final answer = result;
    if (gate case final g?) await g.future;
    return answer;
  }
}
