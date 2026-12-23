import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const table = KPriceLabels.byMainKey;

  PriceNames labels(String? key, {String? parentKey}) =>
      priceLabelsFor(key: key, parentKey: parentKey, table: table);

  group('priceLabelsFor, each main key (Saleh, 2026-12-22)', () {
    const expected = {
      'human': PriceLabelSet.doctorPublic,
      'dental': PriceLabelSet.doctorStudent,
      'labs': PriceLabelSet.doctorPublic,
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
      expect(labels(null, parentKey: 'labs'), PriceLabelSet.doctorPublic);
      expect(labels(null, parentKey: 'dental'), PriceLabelSet.doctorStudent);
    });

    test('a key on the category itself wins over the parent', () {
      expect(labels('human', parentKey: 'dental'), PriceLabelSet.doctorPublic);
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

  group('names from the server', () {
    PriceNames named({
      String? key = 'dental',
      CategoryPriceLabels? own,
      CategoryPriceLabels? parent,
    }) => priceLabelsFor(
      key: key,
      parentKey: null,
      table: table,
      own: own,
      parent: parent,
    );

    test('the category names win over the parent names and the table', () {
      expect(
        named(
          own: (first: 'عيادة', second: 'معهد'),
          parent: (first: 'أ', second: 'ب'),
        ),
        const ServerPriceNames(
          set: PriceLabelSet.doctorStudent,
          first: 'عيادة',
          second: 'معهد',
        ),
      );
    });

    test('each price falls back on its own: category, parent, table', () {
      final names = named(
        own: (first: 'عيادة', second: null),
        parent: (first: 'أ', second: ' ب '),
      );
      expect(names.serverName(PriceTier.first), 'عيادة');
      expect(names.serverName(PriceTier.second), 'ب');
      final half = named(own: (first: null, second: 'معهد'));
      expect(half.serverName(PriceTier.first), isNull);
      expect(half.set, PriceLabelSet.doctorStudent);
    });

    test('missing, blank and the generic API names use the table', () {
      expect(named(), PriceLabelSet.doctorStudent);
      expect(
        named(
          own: (first: ' ', second: ''),
          parent: (first: 'السعر الأول', second: ' السعر الثاني '),
        ),
        PriceLabelSet.doctorStudent,
      );
    });

    test('a category with an unknown key can still be named', () {
      final names = named(
        key: 'veterinary',
        own: (first: 'بيطري', second: null),
      );
      expect(names.serverName(PriceTier.first), 'بيطري');
      expect(names.set, PriceLabelSet.fallback);
    });

    test('equality and text', () {
      const a = ServerPriceNames(set: PriceLabelSet.fallback, first: 'أ');
      expect(
        a.hashCode,
        const ServerPriceNames(
          set: PriceLabelSet.fallback,
          first: 'أ',
        ).hashCode,
      );
      expect('$a', contains('أ'));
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
