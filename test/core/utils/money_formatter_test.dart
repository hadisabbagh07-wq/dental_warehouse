import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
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
}
