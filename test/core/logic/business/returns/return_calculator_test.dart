import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// A lira invoice at 13,000 (today's rate is never used): line 1 is 2 ×
/// 560,000 (an override; the catalog says 585,000), line 2 is 3 × 156,000.
/// Total 1,588,000.
ReturnableInvoice _syp({required int debt, ExchangeRate? rate}) =>
    ReturnableInvoice(
      currency: Currency.syp,
      rate: rate ?? ExchangeRate(13000),
      remainingDebt: Money.syp(debt),
      lines: const [
        ReturnableLine(lineId: 1, unitPrice: Money.syp(560000), sold: 2),
        ReturnableLine(lineId: 2, unitPrice: Money.syp(156000), sold: 3),
      ],
    );

ReturnSettled _settled(ReturnResult r) => r as ReturnSettled;

void main() {
  group('what can be returned', () {
    test('a pick above sold minus returned is blocked, per line', () {
      expect(
        ReturnCalculator.settle(_syp(debt: 0), [
          (lineId: 1, quantity: 3),
          (lineId: 2, quantity: 1),
        ]),
        const ReturnRejected(lines: {1: ReturnIssue.overReturn}),
      );
    });

    test('the same line picked twice counts once, summed', () {
      expect(
        ReturnCalculator.settle(_syp(debt: 0), [
          (lineId: 1, quantity: 1),
          (lineId: 1, quantity: 2),
        ]),
        const ReturnRejected(lines: {1: ReturnIssue.overReturn}),
      );
    });

    test('zero, negative and unknown lines are typed errors', () {
      expect(
        ReturnCalculator.settle(_syp(debt: 0), [
          (lineId: 1, quantity: 0),
          (lineId: 2, quantity: -1),
          (lineId: 9, quantity: 1),
        ]),
        const ReturnRejected(
          lines: {
            1: ReturnIssue.quantityBelowOne,
            2: ReturnIssue.quantityBelowOne,
            9: ReturnIssue.unknownLine,
          },
        ),
      );
    });

    test('nothing picked', () {
      expect(
        ReturnCalculator.settle(_syp(debt: 0), const []),
        const ReturnRejected(nothingPicked: true),
      );
    });
  });

  group('amount', () {
    test('at the sold (overridden) price, never the catalog price', () {
      final r = _settled(
        ReturnCalculator.settle(_syp(debt: 0), [(lineId: 1, quantity: 1)]),
      );
      expect(r.amount, const Money.syp(560000));
      expect(r.quantities, {1: 1});
    });

    test('"≈" uses the invoice rate, not today\'s', () {
      final r = _settled(
        ReturnCalculator.settle(_syp(debt: 0, rate: ExchangeRate(12500)), [
          (lineId: 2, quantity: 1),
        ]),
      );
      // 156,000 / 12,500 = $12.48 (at today's 13,000 it would be $12.00).
      expect(r.equivalent, const Money.usdCents(1248));
    });

    test('a dollar invoice shows lira at its rate', () {
      final usd = ReturnableInvoice(
        currency: Currency.usd,
        rate: ExchangeRate(12000),
        remainingDebt: const Money.usdCents(5000),
        lines: const [
          ReturnableLine(lineId: 7, unitPrice: Money.usdCents(4500), sold: 2),
        ],
      );
      final r = _settled(
        ReturnCalculator.settle(usd, [(lineId: 7, quantity: 2)]),
      );
      expect(r.amount, const Money.usdCents(9000));
      expect(r.equivalent, const Money.syp(1080000));
      expect(r.debtReduction, const Money.usdCents(5000));
      expect(r.cashRefund, const Money.usdCents(4000));
    });
  });

  group('settlement: the invoice debt first, then cash', () {
    for (final (name, debt, wantDebt, wantCash) in [
      ('cash invoice (no debt): all refund', 0, 0, 312000),
      ('debt above the return: all off the debt', 1000000, 312000, 0),
      ('debt exactly the return: all off the debt', 312000, 312000, 0),
      ('debt below the return: debt to 0, then refund', 100000, 100000, 212000),
    ]) {
      test(name, () {
        final r = _settled(
          ReturnCalculator.settle(_syp(debt: debt), [(lineId: 2, quantity: 2)]),
        );
        expect(r.amount, const Money.syp(312000));
        expect(r.debtReduction, Money.syp(wantDebt));
        expect(r.cashRefund, Money.syp(wantCash));
        expect(r.debtReduction + r.cashRefund, r.amount);
      });
    }

    test('a negative remaining debt never refunds more than the return', () {
      final r = _settled(
        ReturnCalculator.settle(_syp(debt: -5000), [(lineId: 2, quantity: 1)]),
      );
      expect(r.debtReduction, const Money.zero(Currency.syp));
      expect(r.cashRefund, const Money.syp(156000));
    });
  });

  test('three returns on one credit invoice, then nothing is left', () {
    // A credit invoice: the whole 1,588,000 is debt.
    var invoice = _syp(debt: 1588000);
    expect(invoice.status, ReturnStatus.none);

    final first = _settled(
      ReturnCalculator.settle(invoice, [(lineId: 1, quantity: 1)]),
    );
    expect(first.debtReduction, const Money.syp(560000));
    invoice = invoice.after(first);
    expect(invoice.status, ReturnStatus.partial);
    expect(invoice.remainingDebt, const Money.syp(1028000));

    final second = _settled(
      ReturnCalculator.settle(invoice, [
        (lineId: 1, quantity: 1),
        (lineId: 2, quantity: 2),
      ]),
    );
    expect(second.amount, const Money.syp(872000));
    expect(second.cashRefund, const Money.zero(Currency.syp));
    invoice = invoice.after(second);
    expect(invoice.remainingDebt, const Money.syp(156000));
    expect(invoice.lines.first.returnable, 0);

    // Line 1 is all back now.
    expect(
      ReturnCalculator.settle(invoice, [(lineId: 1, quantity: 1)]),
      const ReturnRejected(lines: {1: ReturnIssue.overReturn}),
    );

    final third = _settled(
      ReturnCalculator.settle(invoice, [(lineId: 2, quantity: 1)]),
    );
    expect(third.debtReduction, const Money.syp(156000));
    expect(third.cashRefund, const Money.zero(Currency.syp));
    invoice = invoice.after(third);
    expect(invoice.status, ReturnStatus.full);
    expect(invoice.remainingDebt, const Money.zero(Currency.syp));
  });

  test('a partial invoice: debt first, then the rest in cash', () {
    // Paid 1,000,000 of 1,588,000: 588,000 owed.
    final invoice = _syp(debt: 588000);
    final r = _settled(
      ReturnCalculator.settle(invoice, [(lineId: 1, quantity: 2)]),
    );
    expect(r.amount, const Money.syp(1120000));
    expect(r.debtReduction, const Money.syp(588000));
    expect(r.cashRefund, const Money.syp(532000));
  });

  test('values compare by content', () {
    const a = ReturnableLine(lineId: 1, unitPrice: Money.syp(1), sold: 2);
    expect(
      a,
      const ReturnableLine(lineId: 1, unitPrice: Money.syp(1), sold: 2),
    );
    expect(a.hashCode, a.withReturned(0).hashCode);
    final r = ReturnCalculator.settle(_syp(debt: 0), [
      (lineId: 2, quantity: 1),
    ]);
    expect(
      r,
      ReturnCalculator.settle(_syp(debt: 0), [(lineId: 2, quantity: 1)]),
    );
    expect(r.hashCode, isA<int>());
    expect(r.toString(), contains('ReturnSettled'));
    const rejected = ReturnRejected(nothingPicked: true);
    expect(
      rejected.hashCode,
      const ReturnRejected(nothingPicked: true).hashCode,
    );
    expect(rejected.toString(), contains('ReturnRejected'));
  });
}
