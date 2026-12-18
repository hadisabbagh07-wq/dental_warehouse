import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show admin, worker;

/// The fake server, recording what the payment status screen sends.
final class _Spy implements DebtsRepo {
  new(this.inner);

  final FakeSalesRepo inner;
  final sent = <PaymentStatusRequest>[];

  @override
  Future<ApiResult<PaymentModel>> pay(
    int invoiceId,
    PayInvoiceRequest request,
  ) => inner.pay(invoiceId, request);

  @override
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  ) {
    sent.add(request);
    return inner.changePaymentStatus(invoiceId, request);
  }

  @override
  Future<ApiResult<CustomerAccountModel>> account(CustomerId customer) =>
      inner.account(customer);
}

void main() {
  late FakeSalesRepo server;
  late _Spy spy;
  var asAdmin = true;

  setUp(() {
    asAdmin = true;
    server = FakeSalesRepo(
      user: () => asAdmin ? admin : worker,
      latency: Duration.zero,
    );
    spy = _Spy(server);
  });

  PaymentStatusCubit cubit(
    int id, {
    MoneyCurrency currency = MoneyCurrency.syp,
  }) {
    final c = PaymentStatusCubit(server, spy, id, startCurrency: currency);
    addTearDown(c.close);
    return c;
  }

  PaymentStatusReady ready(PaymentStatusCubit c) =>
      c.state as PaymentStatusReady;

  MoneyValue syp(int whole) => MoneyValue.parse(whole, Currency.syp);

  // 498: partly paid (1,755,000 left). 500: a debt. 497: paid (another
  // seller's). 502: paid, walk-in. 496: cancelled.
  test('load: a partly paid invoice allows both, starts on "مدفوعة" with '
      'the exact remaining', () async {
    final c = cubit(498);
    final states = <PaymentStatusState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, const PaymentStatusState.loading());
    final s = ready(c);
    expect(s.change, PaymentStatusChange.paid);
    expect(s.invoice.paymentStatusChanges, [
      PaymentStatusChange.paid,
      PaymentStatusChange.unpaid,
    ]);
    expect(s.dueAmount, syp(1755000));
    expect(s.method, PaymentMethod.cash);
    expect(s.canSubmit, isTrue);
  });

  test('load: a paid invoice starts on "دين"; a debt allows only '
      '"مدفوعة"; a cancelled one allows nothing', () async {
    final paid = cubit(497);
    await paid.load();
    expect(ready(paid).change, PaymentStatusChange.unpaid);
    expect(ready(paid).invoice.paymentStatusChanges, [
      PaymentStatusChange.unpaid,
    ]);
    expect(ready(paid).invoice.debtNeedsCustomer, isFalse);

    final debt = cubit(500);
    await debt.load();
    expect(ready(debt).invoice.paymentStatusChanges, [
      PaymentStatusChange.paid,
    ]);

    final cancelled = cubit(496);
    await cancelled.load();
    expect(ready(cancelled).invoice.paymentStatusChanges, isEmpty);
    expect(ready(cancelled).canSubmit, isFalse);
  });

  test('a paid walk-in invoice cannot become a debt: no change allowed, '
      'nothing is sent', () async {
    final c = cubit(502);
    await c.load();
    final s = ready(c);
    expect(s.invoice.customer, isNull);
    expect(s.invoice.paymentStatusChanges, isEmpty);
    expect(s.invoice.debtNeedsCustomer, isTrue);
    expect(s.change, PaymentStatusChange.paid);
    expect(s.canSubmit, isFalse);
    c.setChange(PaymentStatusChange.unpaid);
    await c.submit();
    expect(spy.sent, isEmpty);
  });

  test("load failure: another seller's invoice is forbidden", () async {
    asAdmin = false;
    final c = cubit(497);
    await c.load();
    expect(
      (c.state as PaymentStatusFailure).error.type,
      ApiErrorType.permission,
    );
  });

  test('"مدفوعة": sends currency, method and the trimmed note once; done '
      "with the server's invoice", () async {
    final c = cubit(500);
    await c.load();
    c
      ..setCurrency(MoneyCurrency.usd)
      ..setMethod(PaymentMethod.card)
      ..setNote('  عند التسليم ');
    expect(ready(c).dueAmount, ready(c).invoice.payment.due.usd);
    await c.submit();
    final sent = spy.sent.single;
    expect(sent.paymentStatus, PaymentStatusChange.paid);
    expect(sent.currency, MoneyCurrency.usd);
    expect(sent.method, PaymentMethod.card);
    expect(sent.note, 'عند التسليم');
    expect(sent.toJson(), {
      'payment_status': 'paid',
      'currency': 'usd',
      'method': 'card',
      'note': 'عند التسليم',
    });
    final done = c.state as PaymentStatusDone;
    expect(done.invoice.payment.status, PaymentStatus.paid);
  });

  test('"دين": sends only the reason (none when blank)', () async {
    final c = cubit(497);
    await c.load();
    c.setReason('   ');
    await c.submit();
    expect(spy.sent.single.toJson(), {'payment_status': 'unpaid'});
    final done = c.state as PaymentStatusDone;
    expect(done.invoice.payment.status, PaymentStatus.unpaid);
  });

  test('switching the change clears the note and the reason', () async {
    final c = cubit(498);
    await c.load();
    c
      ..setNote('x')
      ..setChange(PaymentStatusChange.unpaid);
    expect(ready(c).note, isEmpty);
    c
      ..setReason('y')
      ..setChange(PaymentStatusChange.unpaid);
    expect(ready(c).reason, 'y');
    c.setChange(PaymentStatusChange.paid);
    expect(ready(c).reason, isEmpty);
  });

  test("a 422 keeps the form with the server's error; an edit clears it; "
      'never retried', () async {
    final c = cubit(500);
    await c.load();
    server.failure = const ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      code: 'validation_failed',
      message: 'الدفعة مشتركة مع فواتير أخرى.',
    );
    await c.submit();
    final s = ready(c);
    expect(s.saving, isFalse);
    expect(s.error!.message, 'الدفعة مشتركة مع فواتير أخرى.');
    expect(spy.sent, hasLength(1));
    c.setMethod(PaymentMethod.bankTransfer);
    expect(ready(c).error, isNull);
  });

  test('offline: fails once, not retried', () async {
    final c = cubit(500);
    await c.load();
    server.offline = true;
    await c.submit();
    expect(ready(c).error!.type, ApiErrorType.network);
    expect(spy.sent, hasLength(1));
  });

  test('a worker (if a link reaches them) gets 403', () async {
    asAdmin = false;
    final c = cubit(500);
    await c.load();
    await c.submit();
    expect(ready(c).error!.type, ApiErrorType.permission);
  });

  test('submit is ignored when the invoice allows nothing', () async {
    final c = cubit(496);
    await c.load();
    await c.submit();
    expect(spy.sent, isEmpty);
  });
}
