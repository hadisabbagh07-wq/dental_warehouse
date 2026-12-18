import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:dental_warehouse/core/logic/business/pricing/line_price_tier.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const first = PriceTier.first;
  const second = PriceTier.second;

  PriceTier tier(String? key, CustomerType? type) => defaultPriceTier(
    mainKey: key,
    customerType: type,
    table: KPriceLabels.byMainKey,
  );

  // Saleh's rule, 2026-12-18. Columns: doctor, student, pharmacist, lab,
  // public, walk-in (no customer).
  const rule = <String, List<PriceTier>>{
    'human': [first, second, second, second, second, second],
    'dental': [first, second, first, first, first, first],
    'labs': [second, second, second, first, second, second],
    'pharmacists': [second, second, first, second, second, second],
    'braces': [second, second, first, second, second, second],
    'medical_devices': [second, second, first, second, second, second],
  };
  const customers = <CustomerType?>[
    CustomerType.doctor,
    CustomerType.student,
    CustomerType.pharmacist,
    CustomerType.lab,
    CustomerType.public,
    null,
  ];

  group('defaultPriceTier, every main key × every customer type', () {
    for (final MapEntry(:key, value: tiers) in rule.entries) {
      for (var i = 0; i < customers.length; i++) {
        final who = customers[i]?.name ?? 'walk-in';
        test('$key, $who → ${tiers[i].name}', () {
          expect(tier(key, customers[i]), tiers[i]);
        });
      }
    }

    test('the rule covers every key of the price-name table', () {
      expect(rule.keys.toSet(), KPriceLabels.byMainKey.keys.toSet());
    });

    test('the rule covers every customer type', () {
      expect(customers.whereType<CustomerType>().toSet(), {
        ...CustomerType.values,
      });
    });
  });

  group('defaultPriceTier, walk-in is public', () {
    for (final key in rule.keys) {
      test(key, () {
        expect(tier(key, null), tier(key, CustomerType.public));
      });
    }
  });

  group('defaultPriceTier, null or unknown key → second', () {
    for (final type in customers) {
      test('null key, ${type?.name ?? 'walk-in'}', () {
        expect(tier(null, type), second);
      });
      test('unknown key, ${type?.name ?? 'walk-in'}', () {
        expect(tier('veterinary', type), second);
      });
    }

    test('keys are exact: no case folding', () {
      expect(tier('Dental', CustomerType.doctor), second);
    });
  });

  group('tierFor, by price names', () {
    test('fallback names are always second', () {
      for (final type in customers) {
        expect(tierFor(PriceLabelSet.fallback, type), second);
      }
    });

    test('doctorStudent is first for everyone but students', () {
      expect(tierFor(PriceLabelSet.doctorStudent, CustomerType.lab), first);
      expect(
        tierFor(PriceLabelSet.doctorStudent, CustomerType.student),
        second,
      );
    });
  });

  test('CustomerType has the target Laravel values, in display order', () {
    expect(CustomerType.values.map((t) => t.name), [
      'doctor',
      'student',
      'pharmacist',
      'lab',
      'public',
    ]);
  });
}
