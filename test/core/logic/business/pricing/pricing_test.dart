import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/arabic_search.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/business/pricing/product_prices.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stockStatusOf', () {
    test('out at zero or below', () {
      expect(stockStatusOf(quantity: 0, lowThreshold: 5), StockStatus.out);
      expect(stockStatusOf(quantity: -2, lowThreshold: 5), StockStatus.out);
    });

    test('low at or below the threshold, in stock above it', () {
      expect(stockStatusOf(quantity: 1, lowThreshold: 5), StockStatus.low);
      expect(stockStatusOf(quantity: 5, lowThreshold: 5), StockStatus.low);
      expect(stockStatusOf(quantity: 6, lowThreshold: 5), StockStatus.inStock);
    });

    test('a zero threshold means never low', () {
      expect(stockStatusOf(quantity: 1, lowThreshold: 0), StockStatus.inStock);
    });
  });

  group('ProductPrices', () {
    const retail = Money.usdCents(5000);
    const student = Money.usdCents(4500);
    const wholesale = Money.usdCents(3800);

    test('validate accepts USD, non-negative prices', () {
      final prices = ProductPrices.validate(
        retail: retail,
        student: student,
        wholesale: wholesale,
      );
      expect(prices, isNotNull);
      expect(prices!.of(PriceTier.retail), retail);
      expect(prices.of(PriceTier.student), student);
      expect(prices.of(PriceTier.wholesale), wholesale);
    });

    test('validate rejects negative or non-USD prices', () {
      expect(
        ProductPrices.validate(
          retail: const Money.usdCents(-1),
          student: student,
        ),
        isNull,
      );
      expect(
        ProductPrices.validate(
          retail: retail,
          student: student,
          wholesale: const Money.usdCents(-5),
        ),
        isNull,
      );
      expect(
        ProductPrices.validate(retail: const Money.syp(5000), student: student),
        isNull,
      );
    });

    test('without wholesale (Worker) the tier has no price', () {
      final prices = ProductPrices.validate(retail: retail, student: student)!;
      expect(prices.wholesale, isNull);
      expect(prices.of(PriceTier.wholesale), isNull);
    });

    test('withoutWholesale drops the cost price', () {
      final prices = ProductPrices.validate(
        retail: retail,
        student: student,
        wholesale: wholesale,
      )!;
      expect(prices.withoutWholesale().wholesale, isNull);
      expect(prices.withoutWholesale().retail, retail);
    });

    test('equality', () {
      expect(
        ProductPrices.validate(retail: retail, student: student),
        ProductPrices.validate(retail: retail, student: student),
      );
      expect(
        ProductPrices.validate(retail: retail, student: student).hashCode,
        ProductPrices.validate(retail: retail, student: student).hashCode,
      );
    });
  });

  group('visibleTiers', () {
    test('wholesale only with viewWholesalePrice', () {
      expect(visibleTiers(const {}), [PriceTier.retail, PriceTier.student]);
      expect(visibleTiers(const {Permission.viewWholesalePrice}), [
        PriceTier.retail,
        PriceTier.student,
        PriceTier.wholesale,
      ]);
    });
  });

  group('priceIn', () {
    final rate = ExchangeRate(13000);

    test('USD stays USD', () {
      expect(
        priceIn(const Money.usdCents(4992), Currency.usd, rate),
        const Money.usdCents(4992),
      );
    });

    test('SYP converts with the rate (one rounding point)', () {
      expect(
        priceIn(const Money.usdCents(4992), Currency.syp, rate),
        const Money.syp(648960),
      );
    });

    test('no rate falls back to USD instead of a wrong SYP amount', () {
      expect(
        priceIn(const Money.usdCents(4992), Currency.syp, null),
        const Money.usdCents(4992),
      );
    });
  });

  group('normalizeArabic', () {
    test('folds hamza forms, taa marbuta and alef maqsura', () {
      expect(normalizeArabic('أسنان'), normalizeArabic('اسنان'));
      expect(normalizeArabic('إبر'), 'ابر');
      expect(normalizeArabic('آلة'), 'اله');
      expect(normalizeArabic('مقوى'), 'مقوي');
    });

    test('drops diacritics and tatweel, lowercases Latin', () {
      expect(normalizeArabic('مَبْـــارِد'), 'مبارد');
      expect(normalizeArabic('Filtek Z350'), 'filtek z350');
    });

    test('turns Arabic-Indic digits into ASCII and trims spaces', () {
      expect(normalizeArabic('  ٦٢٩٧  '), '6297');
      expect(normalizeArabic('۶۲'), '62');
    });

    test('matchesSearch: every word must appear', () {
      expect(matchesSearch('كومبوزيت ضوئي فيلتك A2', 'فيلتك a2'), isTrue);
      expect(matchesSearch('كومبوزيت ضوئي فيلتك A2', 'فيلتك A3'), isFalse);
      expect(matchesSearch('إبر تخدير', 'ابر'), isTrue);
      expect(matchesSearch('anything', '   '), isTrue);
    });
  });

  group('shownPrices', () {
    final withCost = ProductPrices.validate(
      retail: const Money.usdCents(4500),
      student: const Money.usdCents(4000),
      wholesale: const Money.usdCents(3200),
    )!;
    final withoutCost = withCost.withoutWholesale();

    test('everyone sees retail then student', () {
      expect(shownPrices(withoutCost, const {}), [
        (tier: PriceTier.retail, usd: const Money.usdCents(4500)),
        (tier: PriceTier.student, usd: const Money.usdCents(4000)),
      ]);
    });

    test(
      'wholesale is shown with viewWholesalePrice when the server sent it',
      () {
        final shown = shownPrices(withCost, {Permission.viewWholesalePrice});
        expect(shown.map((p) => p.tier), [
          PriceTier.retail,
          PriceTier.student,
          PriceTier.wholesale,
        ]);
        expect(shown.last.usd, const Money.usdCents(3200));
      },
    );

    test('no permission: no wholesale, even if a cost price is present', () {
      final shown = shownPrices(withCost, const {});
      expect(shown.map((p) => p.tier), isNot(contains(PriceTier.wholesale)));
      expect(
        shown.map((p) => p.usd),
        isNot(contains(const Money.usdCents(3200))),
      );
    });

    test('permission but no cost price from the server: no wholesale', () {
      final shown = shownPrices(withoutCost, {Permission.viewWholesalePrice});
      expect(shown.map((p) => p.tier), [PriceTier.retail, PriceTier.student]);
    });
  });
}
