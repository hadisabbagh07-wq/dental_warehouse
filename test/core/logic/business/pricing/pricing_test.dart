import 'package:dental_warehouse/core/logic/business/pricing/arabic_search.dart';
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
}
