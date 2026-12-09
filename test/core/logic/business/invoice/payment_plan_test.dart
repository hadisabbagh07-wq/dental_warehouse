import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

const _total = Money.syp(1000000);

Set<PaymentIssue> _issues(PaymentResult r) => switch (r) {
  PaymentRejected(:final issues) => issues,
  PaymentSettled() => const {},
};

void main() {
  group('cash', () {
    test('pays everything; the customer is optional', () {
      final r = settlePayment(
        const PaymentPlan.cash(),
        total: _total,
        hasCustomer: false,
      );
      expect(r, const PaymentSettled(paid: _total, debtAdded: Money.syp(0)));
    });
  });

  group('credit', () {
    test('pays nothing; the whole total becomes debt', () {
      final r = settlePayment(
        const PaymentPlan.credit(),
        total: _total,
        hasCustomer: true,
      );
      expect(r, const PaymentSettled(paid: Money.syp(0), debtAdded: _total));
    });

    test('needs a customer', () {
      final r = settlePayment(
        const PaymentPlan.credit(),
        total: _total,
        hasCustomer: false,
      );
      expect(_issues(r), {PaymentIssue.customerRequired});
    });
  });

  group('partial', () {
    test('the remainder becomes debt', () {
      final r = settlePayment(
        const PaymentPlan.partial(Money.syp(400000)),
        total: _total,
        hasCustomer: true,
      );
      expect(
        r,
        const PaymentSettled(
          paid: Money.syp(400000),
          debtAdded: Money.syp(600000),
        ),
      );
    });

    test('paid must be above zero and below the total', () {
      for (final (paid, issue) in [
        (0, PaymentIssue.paidNotPositive),
        (-5, PaymentIssue.paidNotPositive),
        (1000000, PaymentIssue.paidNotBelowTotal),
        (1000001, PaymentIssue.paidNotBelowTotal),
      ]) {
        final r = settlePayment(
          PaymentPlan.partial(Money.syp(paid)),
          total: _total,
          hasCustomer: true,
        );
        expect(_issues(r), {issue}, reason: '$paid');
      }
      expect(
        settlePayment(
          const PaymentPlan.partial(Money.syp(1)),
          total: _total,
          hasCustomer: true,
        ),
        isA<PaymentSettled>(),
      );
      expect(
        settlePayment(
          const PaymentPlan.partial(Money.syp(999999)),
          total: _total,
          hasCustomer: true,
        ),
        isA<PaymentSettled>(),
      );
    });

    test('reports every issue at once', () {
      final r = settlePayment(
        const PaymentPlan.partial(Money.syp(0)),
        total: _total,
        hasCustomer: false,
      );
      expect(_issues(r), {
        PaymentIssue.customerRequired,
        PaymentIssue.paidNotPositive,
      });
    });

    test('paid in another currency is a programmer error', () {
      expect(
        () => settlePayment(
          const PaymentPlan.partial(Money.usdCents(100)),
          total: _total,
          hasCustomer: true,
        ),
        throwsArgumentError,
      );
    });
  });

  group('credit warning', () {
    test('warns only when the new debt is above the headroom', () {
      expect(
        exceedsCredit(
          debtAdded: const Money.syp(600000),
          headroom: const Money.syp(600000),
        ),
        isFalse,
      );
      expect(
        exceedsCredit(
          debtAdded: const Money.syp(600001),
          headroom: const Money.syp(600000),
        ),
        isTrue,
      );
    });

    test('no limit set: never warns', () {
      expect(
        exceedsCredit(debtAdded: const Money.syp(1), headroom: null),
        isFalse,
      );
    });

    test('a customer already over the limit (negative headroom) warns', () {
      expect(
        exceedsCredit(
          debtAdded: const Money.syp(1),
          headroom: const Money.syp(-5),
        ),
        isTrue,
      );
    });

    test('no new debt: never warns', () {
      expect(
        exceedsCredit(
          debtAdded: const Money.syp(0),
          headroom: const Money.syp(-5),
        ),
        isFalse,
      );
    });
  });

  test('each plan has its saved payment type', () {
    expect(const PaymentPlan.cash().type, PaymentType.cash);
    expect(const PaymentPlan.credit().type, PaymentType.credit);
    expect(const PaymentPlan.partial(Money.syp(1)).type, PaymentType.partial);
  });

  group('value equality (drafts are compared and restored)', () {
    test('plans', () {
      expect(const PaymentPlan.cash(), const PaymentPlan.cash());
      expect(const PaymentPlan.credit(), const PaymentPlan.credit());
      expect(const PaymentPlan.cash(), isNot(const PaymentPlan.credit()));
      expect(
        const PaymentPlan.partial(Money.syp(5)),
        const PaymentPlan.partial(Money.syp(5)),
      );
      expect(
        const PaymentPlan.partial(Money.syp(5)),
        isNot(const PaymentPlan.partial(Money.syp(6))),
      );
      expect({
        const PaymentPlan.cash().hashCode,
        const PaymentPlan.credit().hashCode,
        const PaymentPlan.partial(Money.syp(5)).hashCode,
      }, hasLength(3));
      expect(
        const PaymentPlan.partial(Money.syp(5)).hashCode,
        const PaymentPlan.partial(Money.syp(5)).hashCode,
      );
    });

    test('results', () {
      const a = PaymentSettled(paid: Money.syp(1), debtAdded: Money.syp(2));
      const b = PaymentSettled(paid: Money.syp(1), debtAdded: Money.syp(2));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), contains('debtAdded'));
      const r1 = PaymentRejected({
        PaymentIssue.customerRequired,
        PaymentIssue.paidNotPositive,
      });
      const r2 = PaymentRejected({
        PaymentIssue.paidNotPositive,
        PaymentIssue.customerRequired,
      });
      expect(r1, r2);
      expect(r1.hashCode, r2.hashCode);
      expect(r1, isNot(const PaymentRejected({PaymentIssue.customerRequired})));
      expect(r1.toString(), contains('customerRequired'));
    });
  });
}
