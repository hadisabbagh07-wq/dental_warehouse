import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const f = MoneyFormatter();

  test('SYP: grouped whole lira with the ل.س suffix', () {
    expect(f.format(const Money.syp(188500)), '188,500 ل.س');
    expect(f.format(const Money.syp(0)), '0 ل.س');
    expect(f.format(const Money.syp(999)), '999 ل.س');
    expect(f.format(const Money.syp(1000)), '1,000 ل.س');
    expect(f.format(const Money.syp(12345678)), '12,345,678 ل.س');
    expect(f.format(const Money.syp(-2500)), '-2,500 ل.س');
  });

  test(r'USD: $ prefix, two decimals', () {
    expect(f.format(const Money.usdCents(4992)), r'$49.92');
    expect(f.format(const Money.usdCents(5)), r'$0.05');
    expect(f.format(const Money.usdCents(0)), r'$0.00');
    expect(f.format(const Money.usdCents(100)), r'$1.00');
    expect(f.format(const Money.usdCents(123456789)), r'$1,234,567.89');
    expect(f.format(const Money.usdCents(-4992)), r'-$49.92');
  });

  test('rate: grouped whole lira per dollar, no suffix', () {
    expect(f.rate(ExchangeRate(13000)), '13,000');
    expect(f.rate(ExchangeRate(950)), '950');
  });

  group('formatValue: server amounts, display only (ADR-0005)', () {
    String usd(Object v) => f.formatValue(MoneyValue.parse(v, Currency.usd));
    String syp(Object v) => f.formatValue(MoneyValue.parse(v, Currency.syp));

    test('USD shows 2 decimals, half away from zero', () {
      expect(usd(57.8556), r'$57.86');
      expect(usd(15.0376), r'$15.04');
      expect(usd(1.0525), r'$1.05');
      expect(usd(0.005), r'$0.01');
      expect(usd(0.0049), r'$0.00');
      expect(usd(1234.5), r'$1,234.50');
      expect(usd(-13.9625), r'-$13.96');
      expect(usd(-0.005), r'-$0.01');
    });

    test('SYP shows whole lira, grouped, half away from zero', () {
      expect(syp(7694), '7,694 ل.س');
      expect(syp(332.5), '333 ل.س');
      expect(syp(199.4999), '199 ل.س');
      expect(syp(-332.5), '-333 ل.س');
      expect(syp(0), '0 ل.س');
    });

    test('the value itself is not changed', () {
      final value = MoneyValue.parse(57.8556, Currency.usd);
      f.formatValue(value);
      expect(value.toDecimalString(), '57.8556');
    });
  });

  test('rateValue shows whole lira per dollar, grouped', () {
    const f = MoneyFormatter();
    expect(f.rateValue(MoneyValue.parse(13000, Currency.syp)), '13,000');
    expect(f.rateValue(MoneyValue.parse('13250.5', Currency.syp)), '13,251');
  });

  test('the lowest price allowed: hidden decimals count up', () {
    String lowest(String v, Currency c) =>
        const MoneyFormatter().formatLowestInText(MoneyValue.parse(v, c));
    expect(lowest('1309.25', Currency.syp), '1,310 ل.س');
    expect(lowest('526500', Currency.syp), '526,500 ل.س');
    expect(lowest('9.8501', Currency.usd), contains(r'$9.86'));
    expect(lowest('9.85', Currency.usd), contains(r'$9.85'));
  });
}
