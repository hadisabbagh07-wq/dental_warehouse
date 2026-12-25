import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

const _folder = '12_reports_super_admin/daily_sales_all_roles_';

Map<String, Object?> _data(String name) =>
    apiData('${_folder}_$name')! as Map<String, Object?>;

void main() {
  test('admin: the total and every seller, in the server order', () {
    final report = DailySalesModel.fromJson(_data('admin_every_seller_200'));
    expect(report.date, DateTime(2026, 12, 24));
    expect(report.scope, SalesScope.all);
    expect(report.total.invoicesCount, 5);
    expect(report.total.unitsSold, 16);
    expect(report.total.revenue.toJson(), {'usd': 52, 'syp': 6910});
    expect(report.sellers.map((s) => s.sellerId), [4, 3, 2]);
    expect(report.sellers.first.sellerName, 'لين (وركر)');
    expect(report.sellers.first.revenue.toJson(), {'usd': 30.8, 'syp': 4090});
  });

  test('worker: their own sales only', () {
    final report = DailySalesModel.fromJson(_data('worker_own_sales_only_200'));
    expect(report.scope, SalesScope.own);
    expect(report.total.invoicesCount, 1);
    expect(report.sellers.single.sellerId, 3);
  });

  test('a scope the app does not know is not "all"', () {
    final report = DailySalesModel.fromJson({
      ..._data('admin_every_seller_200'),
      'scope': 'branch',
    });
    expect(report.scope, SalesScope.unknown);
  });
}
