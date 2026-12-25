import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo_impl.dart';
import 'package:dental_warehouse/features/home/web_services/daily_sales_web_services.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_adapter.dart';

final AppUserModel _worker = DemoAccounts.all.first.user;
final AppUserModel _admin = DemoAccounts.all[1].user;
final _noon = DateTime.utc(2026, 12, 9, 12);

FakeAdapter _server({required bool admin, DioExceptionType? error}) =>
    FakeAdapter(
      error: error,
      body: apiResponse(
        '12_reports_super_admin/daily_sales_all_roles__'
        '${admin ? 'admin_every_seller' : 'worker_own_sales_only'}_200',
      ),
    );

DailySalesRepoImpl _impl(HttpClientAdapter server) =>
    DailySalesRepoImpl(DailySalesWebServices(dioFor(server)));

FakeSalesRepo _fake(AppUserModel user, {DateTime Function()? now}) =>
    FakeSalesRepo(
      user: () => user,
      now: now ?? () => _noon,
      latency: Duration.zero,
    );

void main() {
  _contract(
    'DailySalesRepoImpl',
    ({required admin}) => _impl(_server(admin: admin)),
    offline: () =>
        _impl(_server(admin: true, error: DioExceptionType.connectionError)),
  );
  _contract(
    'FakeSalesRepo',
    ({required admin}) => _fake(admin ? _admin : _worker),
    offline: () => _fake(_admin)..offline = true,
  );

  test('DailySalesRepoImpl sends one GET without a date', () async {
    final server = _server(admin: true);
    await _impl(server).today();
    final request = server.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/reports/daily-sales');
    expect(request.queryParameters, isEmpty);
  });

  test('FakeSalesRepo counts a sale once it is finalized', () async {
    final repo = _fake(_worker);
    final before = (await repo.today()).dataOrNull!;
    final draft = (await repo.open(const OpenDraftRequest())).dataOrNull!;
    await repo.addItem(draft.id, const AddItemRequest.product(1, quantity: 1));
    expect(
      (await repo.today()).dataOrNull!.total.toJson(),
      before.total.toJson(),
    );

    final sold = (await repo.finalize(
      draft.id,
      const FinalizeRequest(
        paymentMode: PaymentMode.full,
        paymentCurrency: MoneyCurrency.usd,
      ),
    )).dataOrNull!;
    final after = (await repo.today()).dataOrNull!;
    expect(after.total.invoicesCount, before.total.invoicesCount + 1);
    expect(after.total.unitsSold, before.total.unitsSold + 1);
    expect(
      after.total.revenue.usd.units,
      before.total.revenue.usd.units + sold.totals.adjusted.usd.units,
    );
  });

  test('FakeSalesRepo starts the next UTC day at zero', () async {
    var now = _noon;
    final repo = _fake(_admin, now: () => now);
    expect((await repo.today()).dataOrNull!.total.invoicesCount, isPositive);
    now = _noon.add(const Duration(days: 1));
    final next = (await repo.today()).dataOrNull!;
    expect(next.date, DateTime(2026, 12, 10));
    expect(next.total.invoicesCount, 0);
    expect(next.sellers, isEmpty);
  });
}

void _contract(
  String name,
  DailySalesRepo Function({required bool admin}) create, {
  required DailySalesRepo Function() offline,
}) {
  group('$name contract', () {
    test('an admin gets every seller', () async {
      final report = (await create(admin: true).today()).dataOrNull!;
      expect(report.scope, SalesScope.all);
      expect(report.total.invoicesCount, isPositive);
      expect(report.sellers, isNotEmpty);
    });

    test('a worker gets only their own sales', () async {
      final report = (await create(admin: false).today()).dataOrNull!;
      expect(report.scope, SalesScope.own);
      expect(report.sellers, hasLength(1));
      expect(
        report.sellers.single.revenue.toJson(),
        report.total.revenue.toJson(),
      );
    });

    test('offline is a network failure', () async {
      expect(
        (await offline().today()).errorOrNull,
        const ApiError(ApiErrorType.network),
      );
    });
  });
}
