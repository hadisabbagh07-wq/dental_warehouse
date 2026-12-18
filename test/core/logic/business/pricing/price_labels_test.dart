import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const table = KPriceLabels.byMainKey;

  PriceLabelSet labels(String? key, {String? parentKey}) =>
      priceLabelsFor(key: key, parentKey: parentKey, table: table);

  group('priceLabelsFor, each main key (Saleh, 2026-12-17)', () {
    const expected = {
      'human': PriceLabelSet.doctorPublic,
      'dental': PriceLabelSet.doctorStudent,
      'labs': PriceLabelSet.wholesaleRetail,
      'pharmacists': PriceLabelSet.pharmacistPublic,
      'braces': PriceLabelSet.pharmacistPublic,
      'medical_devices': PriceLabelSet.pharmacistPublic,
    };
    for (final MapEntry(:key, value: set) in expected.entries) {
      test('$key → ${set.name}', () => expect(labels(key), set));
    }

    test('the table has exactly the six fixed keys', () {
      expect(table.keys.toSet(), expected.keys.toSet());
    });
  });

  group('priceLabelsFor, main key from the parent', () {
    test('a subcategory (key null) uses its parent key', () {
      expect(labels(null, parentKey: 'labs'), PriceLabelSet.wholesaleRetail);
      expect(labels(null, parentKey: 'dental'), PriceLabelSet.doctorStudent);
    });

    test('a key on the category itself wins over the parent', () {
      expect(labels('human', parentKey: 'labs'), PriceLabelSet.doctorPublic);
    });
  });

  group('priceLabelsFor, fallback names', () {
    test('null key and no parent', () {
      expect(labels(null), PriceLabelSet.fallback);
    });

    test('null key and a parent with a null key (main category created '
        'later)', () {
      expect(
        priceLabelsFor(key: null, parentKey: null, table: table),
        PriceLabelSet.fallback,
      );
    });

    test('an unknown key', () {
      expect(labels('veterinary'), PriceLabelSet.fallback);
      expect(labels(null, parentKey: 'veterinary'), PriceLabelSet.fallback);
    });

    test('keys are exact: no case folding or trimming', () {
      expect(labels('Dental'), PriceLabelSet.fallback);
      expect(labels(' dental'), PriceLabelSet.fallback);
    });
  });

  group('mainCategoryKey', () {
    test('own key, else parent key, else null', () {
      expect(mainCategoryKey(key: 'braces', parentKey: null), 'braces');
      expect(mainCategoryKey(key: null, parentKey: 'braces'), 'braces');
      expect(mainCategoryKey(key: null, parentKey: null), isNull);
    });
  });

  test('PriceTier has the Laravel values first and second', () {
    expect(PriceTier.values.map((t) => t.name), ['first', 'second']);
  });
}
