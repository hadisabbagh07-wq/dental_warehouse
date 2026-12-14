import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Money? ok(String text, Currency c) => switch (AmountInput.parse(text, c)) {
    Valid(:final value) => value,
    Invalid(:final fieldErrors) => fail('expected valid, got $fieldErrors'),
  };

  String? errorOf(String text, Currency c) =>
      switch (AmountInput.parse(text, c)) {
        Valid() => null,
        Invalid(:final fieldErrors) => fieldErrors[AmountInput.field]!.single,
      };

  group('USD', () {
    test('dollars and cents become cents', () {
      expect(ok('12', Currency.usd), const Money.usdCents(1200));
      expect(ok('12.5', Currency.usd), const Money.usdCents(1250));
      expect(ok('12.05', Currency.usd), const Money.usdCents(1205));
      expect(ok('0.99', Currency.usd), const Money.usdCents(99));
      expect(ok('1,500.00', Currency.usd), const Money.usdCents(150000));
    });

    test('more than two decimals is an error', () {
      expect(errorOf('1.234', Currency.usd), AmountError.tooManyDecimals);
    });
  });

  group('SYP', () {
    test('whole lira, grouping allowed', () {
      expect(ok('500000', Currency.syp), const Money.syp(500000));
      expect(ok('5,000,000', Currency.syp), const Money.syp(5000000));
    });

    test('decimals are an error (no subunit)', () {
      expect(errorOf('10.5', Currency.syp), AmountError.tooManyDecimals);
    });
  });

  test('blank means no amount', () {
    expect(ok('', Currency.usd), isNull);
    expect(ok('   ', Currency.syp), isNull);
  });

  test('Arabic-Indic digits and separators are accepted', () {
    expect(ok('١٢٫٥٠', Currency.usd), const Money.usdCents(1250));
    expect(ok('٥٬٠٠٠', Currency.syp), const Money.syp(5000));
    expect(ok('۱۲', Currency.usd), const Money.usdCents(1200));
  });

  test('anything else is invalid, including negatives', () {
    for (final bad in ['-5', 'abc', '1.2.3', '.', '1..2', '12a', '+3']) {
      expect(errorOf(bad, Currency.usd), AmountError.invalid, reason: bad);
    }
  });

  test('absurdly large amounts are invalid, not an overflow', () {
    expect(errorOf('99999999999999999999', Currency.syp), AmountError.invalid);
  });

  test('format is the grouped editable text for an amount (round-trips)', () {
    expect(AmountInput.format(const Money.usdCents(1250)), '12.50');
    expect(AmountInput.format(const Money.usdCents(7)), '0.07');
    expect(AmountInput.format(const Money.usdCents(123456)), '1,234.56');
    expect(AmountInput.format(const Money.syp(500000)), '500,000');
    expect(AmountInput.format(const Money.syp(999)), '999');
    for (final m in const [
      Money.usdCents(123456),
      Money.syp(42),
      Money.syp(1000000),
    ]) {
      expect(ok(AmountInput.format(m), m.currency), m);
    }
  });

  group('server amounts', () {
    MoneyValue? value(String text, Currency c) =>
        switch (AmountInput.parseValue(text, c)) {
          Valid(:final value) => value,
          Invalid() => null,
        };

    test('parseValue keeps the typed decimal text, same rules', () {
      expect(
        value('١٢٬٥٠٠', Currency.syp),
        MoneyValue.parse(12500, Currency.syp),
      );
      expect(
        value('49.9', Currency.usd),
        MoneyValue.parse('49.9', Currency.usd),
      );
      expect(value('', Currency.usd), isNull);
      expect(
        AmountInput.parseValue('1.5', Currency.syp),
        isA<Invalid<MoneyValue?>>(),
      );
    });

    test('formatValue is the editable shown text', () {
      expect(
        AmountInput.formatValue(MoneyValue.parse(585000, Currency.syp)),
        '585,000',
      );
      expect(
        AmountInput.formatValue(MoneyValue.parse('57.8556', Currency.usd)),
        '57.86',
      );
      expect(
        AmountInput.formatValue(MoneyValue.parse(1250, Currency.usd)),
        '1,250.00',
      );
    });
  });
}
