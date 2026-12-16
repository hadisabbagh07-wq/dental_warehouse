import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/providers/customer_account/customer_account_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show admin, worker;

void main() {
  late FakeSalesRepo server;
  var asAdmin = true;

  setUp(() {
    asAdmin = true;
    server = FakeSalesRepo(
      user: () => asAdmin ? admin : worker,
      latency: Duration.zero,
    );
  });

  CustomerAccountCubit cubit(int id) {
    final c = CustomerAccountCubit(server, CustomerId(id));
    addTearDown(c.close);
    return c;
  }

  test("load: loading, then the server's account", () async {
    final c = cubit(2);
    final states = <CustomerAccountState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, const CustomerAccountState.loading());
    final a = (c.state as CustomerAccountSuccess).account;
    expect(a.customer.id, const CustomerId(2));
    expect(a.openInvoices.map((i) => i.id), [500]);
    expect(a.openInvoices.single.isOverdue, isTrue);
    expect(a.overdueDebt, a.outstandingDebt);
    expect(a.credit.usd.isZero, isFalse);
  });

  test("a worker gets the server's 403", () async {
    asAdmin = false;
    final c = cubit(2);
    await c.load();
    expect(
      (c.state as CustomerAccountFailure).error.type,
      ApiErrorType.permission,
    );
  });

  test('an unknown customer is not found', () async {
    final c = cubit(999);
    await c.load();
    expect(
      (c.state as CustomerAccountFailure).error.type,
      ApiErrorType.notFound,
    );
  });

  test('refresh after a payment shows the new figures', () async {
    final c = cubit(9);
    await c.load();
    final before = (c.state as CustomerAccountSuccess).account;
    final open = before.openInvoices.singleWhere((i) => i.id == 498);
    await server.pay(
      498,
      PayInvoiceRequest(amount: open.due.syp, currency: MoneyCurrency.syp),
    );
    await c.refresh();
    final after = (c.state as CustomerAccountSuccess).account;
    expect(after.openInvoices.map((i) => i.id), isNot(contains(498)));
    expect(after.openInvoicesCount, before.openInvoicesCount - 1);
    expect(after.paid, isNot(before.paid));
  });

  test('a failed refresh keeps the account with a stale error', () async {
    final c = cubit(2);
    await c.load();
    server.failure = const ApiError(ApiErrorType.network);
    await c.refresh();
    final s = c.state as CustomerAccountSuccess;
    expect(s.staleError!.type, ApiErrorType.network);
    expect(s.account.customer.id, const CustomerId(2));
  });

  test('a failed first load is a failure', () async {
    server.failure = const ApiError(ApiErrorType.network);
    final c = cubit(2);
    await c.load();
    expect(c.state, isA<CustomerAccountFailure>());
  });
}
