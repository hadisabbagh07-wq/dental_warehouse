import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MoneyValue usd(Object? json) => MoneyValue.parse(json, Currency.usd);

  group('parse keeps the exact server value', () {
    test('ints, doubles and decimal strings', () {
      expect(usd(150).units, 1500000);
      expect(usd(57.8556).units, 578556);
      expect(usd(332.5).units, 3325000);
      expect(usd(0.35).units, 3500);
      expect(usd(1.0526).units, 10526);
      expect(usd('15.0376').units, 150376);
      expect(usd(' 7 ').units, 70000);
      expect(usd(0).isZero, isTrue);
    });

    test('negatives', () {
      expect(usd(-2.5).units, -25000);
      expect(usd(-2.5).isNegative, isTrue);
      expect(usd('-0.0001').units, -1);
    });

    test('exponent forms, as a double may print them', () {
      expect(usd(1e-4).units, 1);
      expect(usd('1.5e2').units, 1500000);
      expect(usd('2.50000').units, 25000);
    });

    test('a double is read through its text, never through maths', () {
      // 0.1 + 0.2 as a double is 0.30000000000000004: more than 4 decimals.
      expect(() => usd(0.1 + 0.2), throwsFormatException);
      expect(usd(0.3).units, 3000);
    });

    test('bad values throw FormatException', () {
      for (final bad in <Object?>[
        null,
        true,
        '',
        'abc',
        '1.2.3',
        '1.23456',
        double.nan,
        double.infinity,
        <String, Object?>{},
      ]) {
        expect(() => usd(bad), throwsFormatException, reason: '$bad');
      }
    });
  });

  test('toDecimalString is the exact text without trailing zeros', () {
    expect(usd(57.8556).toDecimalString(), '57.8556');
    expect(usd(332.5).toDecimalString(), '332.5');
    expect(usd(7694).toDecimalString(), '7694');
    expect(usd(0).toDecimalString(), '0');
    expect(usd(-0.05).toDecimalString(), '-0.05');
  });

  test('equality is value and currency', () {
    expect(usd(1.5), MoneyValue.parse('1.50', Currency.usd));
    expect(usd(1.5), isNot(MoneyValue.parse(1.5, Currency.syp)));
    expect(usd(1.5).hashCode, usd('1.5').hashCode);
    expect(usd(1.5).toString(), 'MoneyValue(1.5 USD)');
  });

  test('isLessThan compares one currency, never two', () {
    expect(usd(1.5).isLessThan(usd(1.5001)), isTrue);
    expect(usd(1.5).isLessThan(usd(1.5)), isFalse);
    expect(usd(-1).isLessThan(usd(0)), isTrue);
    expect(
      () => usd(1).isLessThan(MoneyValue.parse(2, Currency.syp)),
      throwsArgumentError,
    );
  });

  test('Currency.other is the other side of a pair', () {
    expect(Currency.usd.other, Currency.syp);
    expect(Currency.syp.other, Currency.usd);
  });
}
