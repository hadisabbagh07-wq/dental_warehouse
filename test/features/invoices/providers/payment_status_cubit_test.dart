import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show admin, worker;

/// The fake server, recording what the payment status screen sends.
final class _Spy implements PaymentStatusRepo {
  new(this.inner);

  final FakeSalesRepo inner;
  final sent = <Map<String, Object?>>[];

  @override
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  ) {
    sent.add(request.toJson());
    return inner.changePaymentStatus(invoiceId, request);
  }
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

  test('load: a partly paid invoice starts on "مدفوعة"', () async {
    final c = cubit(498);
    final states = <PaymentStatusState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, const PaymentStatusState.loading());
    final s = ready(c);
    expect(s.change, PaymentStatusChange.paid);
    expect(s.due, syp(1755000));
    expect(s.paid, syp(585000));
    expect(s.canPay, isTrue);
    expect(s.canUnpay, isTrue);
    expect(s.canSave, isTrue);
  });

  test('load: a paid invoice starts on "دين"', () async {
    final c = cubit(497);
    await c.load();
    expect(ready(c).change, PaymentStatusChange.unpaid);
    expect(ready(c).canPay, isFalse);
  });

  test('load failure keeps the server error', () async {
    final c = cubit(9999);
    await c.load();
    expect((c.state as PaymentStatusFailure).error.type, ApiErrorType.notFound);
  });

  test('"مدفوعة": sends currency, method and the trimmed note', () async {
    final c = cubit(498);
    await c.load();
    c
      ..setCurrency(MoneyCurrency.usd)
      ..setMethod(PaymentMethod.card)
      ..setNote('  حوالة  ');
    await c.save();
    expect(spy.sent.single, {
      'payment_status': 'paid',
      'currency': 'usd',
      'method': 'card',
      'note': 'حوالة',
    });
    final done = c.state as PaymentStatusDone;
    expect(done.invoice.payment.status, PaymentStatus.paid);
  });

  test('"دين": sends only the reason, blank means none', () async {
    final c = cubit(497);
    await c.load();
    c.setReason('   ');
    await c.save();
    expect(spy.sent.single, {'payment_status': 'unpaid'});
    expect(
      (c.state as PaymentStatusDone).invoice.payment.status,
      PaymentStatus.unpaid,
    );
  });

  test('nothing to change: save sends nothing', () async {
    final c = cubit(501);
    await c.load();
    c.choose(PaymentStatusChange.unpaid);
    expect(ready(c).canSave, isFalse);
    await c.save();
    expect(spy.sent, isEmpty);
  });

  test('a refusal keeps the form with the server error', () async {
    final c = cubit(498);
    await c.load();
    asAdmin = false;
    await c.save();
    final s = ready(c);
    expect(s.saving, isFalse);
    expect(s.error?.code, ApiCodes.forbidden);
    // Editing clears it.
    c.choose(PaymentStatusChange.unpaid);
    expect(ready(c).error, isNull);
  });

  test('edits are ignored while saving', () async {
    final c = cubit(498);
    await c.load();
    final pending = c.save();
    c.choose(PaymentStatusChange.unpaid);
    expect(ready(c).change, PaymentStatusChange.paid);
    await pending;
  });
}
