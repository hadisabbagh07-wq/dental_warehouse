import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/discount_warning.dart';
import 'package:flutter_test/flutter_test.dart';

MoneyValue usd(String v) => MoneyValue.parse(v, Currency.usd);
MoneyValue syp(String v) => MoneyValue.parse(v, Currency.syp);

void main() {
  group('largeDiscountPercent (warn above 25% below the list price)', () {
    test('24.99% below: no warning (USD and SYP)', () {
      expect(
        largeDiscountPercent(list: usd('100'), price: usd('75.01')),
        isNull,
      );
      expect(
        largeDiscountPercent(list: syp('1000000'), price: syp('750100')),
        isNull,
      );
    });

    test('exactly 25% below: no warning, the rule is "more than 25%"', () {
      expect(largeDiscountPercent(list: usd('100'), price: usd('75')), isNull);
      expect(
        largeDiscountPercent(list: syp('1000000'), price: syp('750000')),
        isNull,
      );
    });

    test('25.01% below: warns, shown rounded down as 25 (USD and SYP)', () {
      expect(largeDiscountPercent(list: usd('100'), price: usd('74.99')), 25);
      expect(
        largeDiscountPercent(list: syp('1000000'), price: syp('749900')),
        25,
      );
    });

    test('exact on 4 decimals, no double rounding', () {
      expect(
        largeDiscountPercent(list: usd('57.8556'), price: usd('43.3917')),
        isNull,
      );
      expect(
        largeDiscountPercent(list: usd('57.8556'), price: usd('43.3916')),
        25,
      );
    });

    test('a deep cut shows its own percent, rounded down', () {
      expect(
        largeDiscountPercent(list: syp('585000'), price: syp('300000')),
        48,
      );
      expect(largeDiscountPercent(list: usd('45'), price: usd('0')), 100);
    });

    test('an equal or higher price never warns', () {
      expect(largeDiscountPercent(list: usd('45'), price: usd('45')), isNull);
      expect(largeDiscountPercent(list: usd('45'), price: usd('90')), isNull);
    });

    test('a zero or negative list price never warns', () {
      expect(largeDiscountPercent(list: usd('0'), price: usd('0')), isNull);
      expect(largeDiscountPercent(list: usd('-1'), price: usd('0')), isNull);
    });

    test('two currencies are never compared', () {
      expect(largeDiscountPercent(list: usd('100'), price: syp('1')), isNull);
    });
  });
}
