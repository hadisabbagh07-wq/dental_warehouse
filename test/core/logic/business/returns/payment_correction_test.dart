import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:flutter_test/flutter_test.dart';

const _total = Money.syp(1000000);
const _zero = Money.syp(0);

CorrectableInvoice _invoice({
  PaymentSettled current = const PaymentSettled(paid: _total, debtAdded: _zero),
  bool hasCustomer = true,
  bool hasReturns = false,
}) => CorrectableInvoice(
  total: _total,
  current: current,
  hasCustomer: hasCustomer,
  hasReturns: hasReturns,
);

void main() {
  test('cash → credit: the whole total is added to the debt', () {
    final r = PaymentCorrection.apply(
      _invoice(),
      const PaymentPlan.credit(),
      reason: '  الزبون لم يدفع  ',
    );
    expect(
      r,
      const CorrectionAccepted(
        before: PaymentSettled(paid: _total, debtAdded: _zero),
        after: PaymentSettled(paid: _zero, debtAdded: _total),
        reason: 'الزبون لم يدفع',
      ),
    );
    expect((r as CorrectionAccepted).debtChange, _total);
  });

  test('credit → partial: the debt goes down by what was paid', () {
    final r = PaymentCorrection.apply(
      _invoice(
        current: const PaymentSettled(paid: _zero, debtAdded: _total),
      ),
      const PaymentPlan.partial(Money.syp(400000)),
      reason: 'دفع جزءاً',
    );
    expect((r as CorrectionAccepted).debtChange, const Money.syp(-400000));
    expect(r.after.debtAdded, const Money.syp(600000));
  });

  test('partial → cash: the debt is cleared', () {
    final r = PaymentCorrection.apply(
      _invoice(
        current: const PaymentSettled(
          paid: Money.syp(400000),
          debtAdded: Money.syp(600000),
        ),
      ),
      const PaymentPlan.cash(),
      reason: 'خطأ في الإدخال عند البيع',
    );
    expect((r as CorrectionAccepted).debtChange, const Money.syp(-600000));
  });

  test('a reason is required', () {
    expect(
      PaymentCorrection.apply(
        _invoice(),
        const PaymentPlan.credit(),
        reason: '   ',
      ),
      const CorrectionRejected(issues: {CorrectionIssue.reasonRequired}),
    );
  });

  test('no correction once the invoice has returns', () {
    expect(
      PaymentCorrection.apply(
        _invoice(hasReturns: true),
        const PaymentPlan.credit(),
        reason: 'خطأ',
      ),
      const CorrectionRejected(issues: {CorrectionIssue.hasReturns}),
    );
  });

  test('credit and partial need a customer; partial bounds', () {
    expect(
      PaymentCorrection.apply(
        _invoice(hasCustomer: false),
        const PaymentPlan.credit(),
        reason: 'خطأ',
      ),
      const CorrectionRejected(payment: {PaymentIssue.customerRequired}),
    );
    expect(
      PaymentCorrection.apply(
        _invoice(),
        const PaymentPlan.partial(_total),
        reason: 'خطأ',
      ),
      const CorrectionRejected(payment: {PaymentIssue.paidNotBelowTotal}),
    );
    expect(
      PaymentCorrection.apply(
        _invoice(),
        const PaymentPlan.partial(_zero),
        reason: '',
      ),
      const CorrectionRejected(
        issues: {CorrectionIssue.reasonRequired},
        payment: {PaymentIssue.paidNotPositive},
      ),
    );
  });

  test('the same payment again is not a correction', () {
    expect(
      PaymentCorrection.apply(
        _invoice(),
        const PaymentPlan.cash(),
        reason: 'خطأ',
      ),
      const CorrectionRejected(issues: {CorrectionIssue.unchanged}),
    );
  });

  test('values compare by content', () {
    const a = CorrectionRejected(issues: {CorrectionIssue.hasReturns});
    expect(
      a.hashCode,
      const CorrectionRejected(issues: {CorrectionIssue.hasReturns}).hashCode,
    );
    expect(a.toString(), contains('hasReturns'));
    final ok = PaymentCorrection.apply(
      _invoice(),
      const PaymentPlan.credit(),
      reason: 'x',
    );
    expect(ok.hashCode, isA<int>());
  });
}
