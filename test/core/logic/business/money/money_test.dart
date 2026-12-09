import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Currency', () {
    test('USD counts cents, SYP counts whole lira', () {
      expect(Currency.usd.minorUnitsPerMajor, 100);
      expect(Currency.syp.minorUnitsPerMajor, 1);
      expect(Currency.usd.code, 'USD');
      expect(Currency.syp.code, 'SYP');
    });
  });

  group('Money construction', () {
    test('stores minor units and currency', () {
      const price = Money(4992, Currency.usd);
      expect(price.minorUnits, 4992);
      expect(price.currency, Currency.usd);
    });

    test('named constructors', () {
      expect(const Money.usdCents(150), const Money(150, Currency.usd));
      expect(const Money.syp(188500), const Money(188500, Currency.syp));
      expect(const Money.zero(Currency.syp), const Money(0, Currency.syp));
    });

    test('is a const value object with value equality', () {
      const a = Money(100, Currency.usd);
      const b = Money(100, Currency.usd);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const Money(100, Currency.syp)));
      expect(a, isNot(const Money(101, Currency.usd)));
    });
  });

  group('Money arithmetic', () {
    test('adds and subtracts the same currency', () {
      const a = Money.usdCents(1050);
      const b = Money.usdCents(275);
      expect(a + b, const Money.usdCents(1325));
      expect(a - b, const Money.usdCents(775));
    });

    test('subtraction can go negative', () {
      final result = const Money.syp(1000) - const Money.syp(2500);
      expect(result, const Money.syp(-1500));
      expect(result.isNegative, isTrue);
      expect(result.isPositive, isFalse);
    });

    test('negation flips the sign', () {
      expect(-const Money.syp(500), const Money.syp(-500));
    });

    test('times multiplies by a whole quantity', () {
      expect(const Money.usdCents(4992).times(3), const Money.usdCents(14976));
      expect(const Money.usdCents(4992).times(0), const Money.usdCents(0));
      expect(() => const Money.usdCents(1).times(-1), throwsArgumentError);
    });

    test('zero, positive and negative checks', () {
      expect(const Money.syp(0).isZero, isTrue);
      expect(const Money.syp(0).isNegative, isFalse);
      expect(const Money.syp(0).isPositive, isFalse);
      expect(const Money.syp(1).isPositive, isTrue);
    });

    test('mixing currencies is a programmer error', () {
      const usd = Money.usdCents(100);
      const syp = Money.syp(100);
      expect(() => usd + syp, throwsArgumentError);
      expect(() => usd - syp, throwsArgumentError);
      expect(() => usd.compareTo(syp), throwsArgumentError);
      expect(() => usd < syp, throwsArgumentError);
    });

    test('sum adds a list and returns zero for an empty list', () {
      expect(
        Money.sum(Currency.usd, const [
          Money.usdCents(100),
          Money.usdCents(250),
          Money.usdCents(-50),
        ]),
        const Money.usdCents(300),
      );
      expect(Money.sum(Currency.syp, const []), const Money.zero(Currency.syp));
      expect(
        () => Money.sum(Currency.usd, const [Money.syp(1)]),
        throwsArgumentError,
      );
    });
  });

  group('Money ordering', () {
    test('compares amounts of the same currency', () {
      const low = Money.usdCents(999);
      const high = Money.usdCents(1000);
      expect(low < high, isTrue);
      expect(low <= high, isTrue);
      expect(high > low, isTrue);
      expect(high >= low, isTrue);
      expect(low <= low, isTrue);
      expect(high >= high, isTrue);
      expect(low.compareTo(high), lessThan(0));
      expect(high.compareTo(low), greaterThan(0));
      expect(low.compareTo(low), 0);
      final sorted = [high, low]..sort();
      expect(sorted, [low, high]);
    });
  });

  test('toString is for debugging only and never used for display', () {
    expect(const Money.usdCents(4992).toString(), 'Money(4992 USD minor)');
    expect(const Money.syp(-5).toString(), 'Money(-5 SYP minor)');
  });
}
