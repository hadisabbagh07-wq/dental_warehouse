import 'package:dental_warehouse/core/logic/business/customers/customer_role.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tiersShownFor', () {
    test('dental shows student and doctor', () {
      expect(tiersShownFor(PriceGroup.dental), [
        PricingTier.student,
        PricingTier.doctor,
      ]);
    });

    test('pharmacy shows pharmacist and public', () {
      expect(tiersShownFor(PriceGroup.pharmacy), [
        PricingTier.pharmacist,
        PricingTier.public,
      ]);
    });

    test('an unknown group shows all four', () {
      expect(tiersShownFor(null), PricingTier.values);
    });
  });

  group('tierForCustomer', () {
    const table = {
      (PriceGroup.dental, CustomerRole.student): PricingTier.student,
      (PriceGroup.dental, CustomerRole.doctor): PricingTier.doctor,
      (PriceGroup.dental, CustomerRole.pharmacist): PricingTier.doctor,
      (PriceGroup.dental, CustomerRole.public): PricingTier.doctor,
      (PriceGroup.pharmacy, CustomerRole.pharmacist): PricingTier.pharmacist,
      (PriceGroup.pharmacy, CustomerRole.public): PricingTier.public,
      (PriceGroup.pharmacy, CustomerRole.student): PricingTier.public,
      (PriceGroup.pharmacy, CustomerRole.doctor): PricingTier.public,
      (null, CustomerRole.student): PricingTier.student,
      (null, CustomerRole.doctor): PricingTier.doctor,
      (null, CustomerRole.pharmacist): PricingTier.pharmacist,
      (null, CustomerRole.public): PricingTier.public,
    };
    for (final MapEntry(key: (group, role), value: tier) in table.entries) {
      test('${group?.name ?? 'unknown'} + ${role.name} → ${tier.name}', () {
        expect(tierForCustomer(group, role), tier);
      });
    }

    test('the price a customer pays is always one the product shows', () {
      for (final group in PriceGroup.values) {
        for (final role in CustomerRole.values) {
          expect(tiersShownFor(group), contains(tierForCustomer(group, role)));
        }
      }
    });
  });

  group('resolvePriceGroup', () {
    const map = {1: PriceGroup.pharmacy, 9: PriceGroup.dental};

    test('the group sent by the server wins', () {
      expect(
        resolvePriceGroup(
          sent: PriceGroup.dental,
          mainCategoryId: 1,
          byMainCategory: map,
        ),
        PriceGroup.dental,
      );
    });

    test('otherwise the main category map decides', () {
      expect(
        resolvePriceGroup(sent: null, mainCategoryId: 1, byMainCategory: map),
        PriceGroup.pharmacy,
      );
      expect(
        resolvePriceGroup(sent: null, mainCategoryId: 9, byMainCategory: map),
        PriceGroup.dental,
      );
    });

    test('an unlisted main category is unknown', () {
      expect(
        resolvePriceGroup(sent: null, mainCategoryId: 5, byMainCategory: map),
        isNull,
      );
    });
  });
}
