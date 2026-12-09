import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExchangeRate', () {
    test('holds SYP per 1 USD as an int', () {
      expect(ExchangeRate(13000).sypPerUsd, 13000);
    });

    test('rejects zero and negative rates', () {
      expect(() => ExchangeRate(0), throwsArgumentError);
      expect(() => ExchangeRate(-1), throwsArgumentError);
    });

    test('has value equality', () {
      expect(ExchangeRate(13000), ExchangeRate(13000));
      expect(ExchangeRate(13000).hashCode, ExchangeRate(13000).hashCode);
      expect(ExchangeRate(13000), isNot(ExchangeRate(13001)));
      expect(ExchangeRate(13000).toString(), 'ExchangeRate(13000 SYP/USD)');
    });
  });

  group('ExchangeRate.toSyp', () {
    final rate = ExchangeRate(13000);

    test(r'$1.00 at 13,000 is 13,000 SYP', () {
      expect(rate.toSyp(const Money.usdCents(100)), const Money.syp(13000));
    });

    test(r'$0.01 at 13,000 is 130 SYP (exact)', () {
      expect(rate.toSyp(const Money.usdCents(1)), const Money.syp(130));
    });

    test(r'$49.92 at 13,000 is 648,960 SYP', () {
      expect(rate.toSyp(const Money.usdCents(4992)), const Money.syp(648960));
    });

    test('exactly half a lira rounds up', () {
      // $0.01 at 13,050 = 130.5 SYP -> 131
      expect(
        ExchangeRate(13050).toSyp(const Money.usdCents(1)),
        const Money.syp(131),
      );
    });

    test('just below half a lira rounds down', () {
      // $0.01 at 13,049 = 130.49 SYP -> 130
      expect(
        ExchangeRate(13049).toSyp(const Money.usdCents(1)),
        const Money.syp(130),
      );
    });

    test('just above half a lira rounds up', () {
      // $0.01 at 13,051 = 130.51 SYP -> 131
      expect(
        ExchangeRate(13051).toSyp(const Money.usdCents(1)),
        const Money.syp(131),
      );
    });

    test('negative amounts round half away from zero (symmetric)', () {
      // -$0.01 at 13,050 = -130.5 SYP -> -131, mirror of the positive case
      expect(
        ExchangeRate(13050).toSyp(const Money.usdCents(-1)),
        const Money.syp(-131),
      );
      expect(
        ExchangeRate(13049).toSyp(const Money.usdCents(-1)),
        const Money.syp(-130),
      );
    });

    test(r'$0 is 0 SYP', () {
      expect(rate.toSyp(const Money.usdCents(0)), const Money.syp(0));
    });

    test('large amounts do not overflow', () {
      // $10,000,000.00 at 1,000,000 SYP/USD = 10^13 SYP
      expect(
        ExchangeRate(1000000).toSyp(const Money.usdCents(1000000000)),
        const Money.syp(10000000000000),
      );
    });

    test('a rate of 1 converts cents with half-up rounding', () {
      final one = ExchangeRate(1);
      expect(one.toSyp(const Money.usdCents(49)), const Money.syp(0));
      expect(one.toSyp(const Money.usdCents(50)), const Money.syp(1));
      expect(one.toSyp(const Money.usdCents(150)), const Money.syp(2));
    });

    test('only USD can be converted', () {
      expect(() => rate.toSyp(const Money.syp(100)), throwsArgumentError);
    });
  });
}
