import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/providers/debt_payment/debt_payment_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show admin, worker;

/// The fake server, recording what the payment screen sends.
final class _Spy implements DebtsRepo {
  new(this.inner);

  final FakeSalesRepo inner;
  final sent = <PayInvoiceRequest>[];

  @override
  Future<ApiResult<PaymentModel>> pay(
    int invoiceId,
    PayInvoiceRequest request,
  ) {
    sent.add(request);
    return inner.pay(invoiceId, request);
  }

  @override
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  ) => inner.changePaymentStatus(invoiceId, request);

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

  DebtPaymentCubit cubit(int id, {MoneyCurrency currency = MoneyCurrency.syp}) {
    final c = DebtPaymentCubit(server, spy, id, startCurrency: currency);
    addTearDown(c.close);
    return c;
  }

  DebtPaymentReady ready(DebtPaymentCubit c) => c.state as DebtPaymentReady;

  MoneyValue syp(int whole) => MoneyValue.parse(whole, Currency.syp);

  test('load: the invoice in the starting currency, nothing typed', () async {
    final c = cubit(498);
    final states = <DebtPaymentState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, const DebtPaymentState.loading());
    final s = ready(c);
    expect(s.invoice.id, 498);
    expect(s.currency, MoneyCurrency.syp);
    expect(s.method, PaymentMethod.cash);
    expect(s.remaining, syp(1755000));
    expect(s.canPay, isFalse);
  });

  test("load failure: another seller's invoice is forbidden", () async {
    asAdmin = false;
    final c = cubit(497);
    await c.load();
    expect((c.state as DebtPaymentFailure).error.type, ApiErrorType.permission);
  });

  test('typing parses the amount; a bad amount has an error code', () async {
    final c = cubit(498);
    await c.load();
    c.setAmountText('500,000');
    expect(ready(c).amount, syp(500000));
    expect(ready(c).canPay, isTrue);
    c.setAmountText('12.5');
    expect(ready(c).amount, isNull);
    expect(ready(c).amountError, AmountError.tooManyDecimals);
    expect(ready(c).canPay, isFalse);
    c.setAmountText('0');
    expect(ready(c).canPay, isFalse);
  });

  test('pay part: sends amount, currency and method once, then reads the '
      'invoice again for the new remaining', () async {
    final c = cubit(498);
    await c.load();
    c
      ..setMethod(PaymentMethod.bankTransfer)
      ..setAmountText('500000');
    await c.pay();
    expect(spy.sent, hasLength(1));
    final sent = spy.sent.single;
    expect(sent.amount, syp(500000));
    expect(sent.currency, MoneyCurrency.syp);
    expect(sent.method, PaymentMethod.bankTransfer);
    final done = c.state as DebtPaymentDone;
    expect(done.payment.amount, syp(500000));
    expect(done.invoice!.payment.due.syp, syp(1255000));
    expect(done.invoice!.payment.status, PaymentStatus.partial);
  });

  test('"كامل المتبقي" sends the server\'s remaining exactly and clears '
      'the invoice', () async {
    final c = cubit(498, currency: MoneyCurrency.usd);
    await c.load();
    c.payRemaining();
    final s = ready(c);
    expect(s.full, isTrue);
    expect(s.amount, s.invoice.payment.due.usd);
    await c.pay();
    expect(spy.sent.single.amount, s.invoice.payment.due.usd);
    expect(spy.sent.single.currency, MoneyCurrency.usd);
    final done = c.state as DebtPaymentDone;
    expect(done.invoice!.payment.due.usd.isZero, isTrue);
    expect(done.invoice!.payment.status, PaymentStatus.paid);
  });

  test('a currency change after "كامل المتبقي" follows the currency', () async {
    final c = cubit(498);
    await c.load();
    c
      ..payRemaining()
      ..setCurrency(MoneyCurrency.usd);
    final s = ready(c);
    expect(s.full, isTrue);
    expect(s.amount, s.invoice.payment.due.usd);
  });

  test('typing after "كامل المتبقي" leaves it', () async {
    final c = cubit(498);
    await c.load();
    c
      ..payRemaining()
      ..setAmountText('1000');
    expect(ready(c).full, isFalse);
    expect(ready(c).amount, syp(1000));
  });

  test("more than the remaining: the server's amount error, nothing "
      'recorded, no retry', () async {
    final c = cubit(498);
    await c.load();
    c.setAmountText('2000000');
    await c.pay();
    final s = ready(c);
    expect(s.saving, isFalse);
    expect(s.error!.type, ApiErrorType.validation);
    expect(s.error!.errorsFor('amount'), [
      'المبلغ أكبر من المتبقي على الفاتورة.',
    ]);
    expect(spy.sent, hasLength(1));
    expect(
      (await server.invoice(498)).dataOrNull!.payment.due.syp,
      syp(1755000),
    );
    // Editing the amount clears the error.
    c.setAmountText('1000');
    expect(ready(c).error, isNull);
  });

  test('offline: the payment fails and is not retried', () async {
    final c = cubit(498);
    await c.load();
    c.setAmountText('1000');
    server.failure = const ApiError(ApiErrorType.network);
    await c.pay();
    expect(ready(c).error!.type, ApiErrorType.network);
    expect(spy.sent, hasLength(1));
  });

  test(
    'a worker paying their own invoice gets 403, nothing recorded',
    () async {
      asAdmin = false;
      final c = cubit(498);
      await c.load();
      c.setAmountText('1000');
      await c.pay();
      expect(ready(c).error!.type, ApiErrorType.permission);
      expect(
        (await server.invoice(498)).dataOrNull!.payment.due.syp,
        syp(1755000),
      );
    },
  );

  test('pay is ignored without an amount', () async {
    final c = cubit(498);
    await c.load();
    await c.pay();
    expect(spy.sent, isEmpty);
  });

  test('the payment landed but the invoice read failed: done without the '
      'invoice', () async {
    final reader = _FailingReadAfterPay(server);
    final c = DebtPaymentCubit(reader, spy, 498);
    addTearDown(c.close);
    await c.load();
    c.setAmountText('1000');
    reader.fail = true;
    await c.pay();
    final done = c.state as DebtPaymentDone;
    expect(done.invoice, isNull);
    // The receipt still says who paid.
    expect(done.customerName, isNotNull);
    expect(done.payment.amount, syp(1000));
  });
}

final class _FailingReadAfterPay implements InvoiceReader {
  new(this.inner);

  final FakeSalesRepo inner;
  bool fail = false;

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) async => fail
      ? const Failure(ApiError(ApiErrorType.network))
      : await inner.invoice(id);

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) =>
      inner.byNumber(invoiceNumber);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
