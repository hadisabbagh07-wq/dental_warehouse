import 'package:dental_warehouse/core/logic/business/customers/customer_role.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

/// Which prices a product shows (CLAUDE.md section 1, ADR-0005).
@JsonEnum()
enum PriceGroup { dental, pharmacy }

/// The four prices every product has, with the exact Laravel keys of
/// `prices` and the values of `price_tier`.
@JsonEnum()
enum PricingTier { student, doctor, pharmacist, public }

/// The tiers shown for a product of [group], in display order. An unknown
/// group (null) shows all four.
List<PricingTier> tiersShownFor(PriceGroup? group) => switch (group) {
  PriceGroup.dental => const [PricingTier.student, PricingTier.doctor],
  PriceGroup.pharmacy => const [PricingTier.pharmacist, PricingTier.public],
  null => PricingTier.values,
};

/// The price a customer of [role] pays for a product of [group]. Display
/// only: the server prices the sale.
///
/// - dental: student → student, doctor → doctor, pharmacist / public → doctor
/// - pharmacy: pharmacist → pharmacist, public → public, student / doctor →
///   public
/// - unknown group (null): the tier with the role's own name.
PricingTier tierForCustomer(PriceGroup? group, CustomerRole role) =>
    switch ((group, role)) {
      (PriceGroup.dental, CustomerRole.student) => PricingTier.student,
      (PriceGroup.dental, _) => PricingTier.doctor,
      (PriceGroup.pharmacy, CustomerRole.pharmacist) => PricingTier.pharmacist,
      (PriceGroup.pharmacy, _) => PricingTier.public,
      (null, CustomerRole.student) => PricingTier.student,
      (null, CustomerRole.doctor) => PricingTier.doctor,
      (null, CustomerRole.pharmacist) => PricingTier.pharmacist,
      (null, CustomerRole.public) => PricingTier.public,
    };

/// The group of a product: the category's `price_group` when the server
/// sends one ([sent]), otherwise the main category's entry in
/// [byMainCategory] (`KPriceGroups`), otherwise unknown (null).
PriceGroup? resolvePriceGroup({
  required PriceGroup? sent,
  required int mainCategoryId,
  required Map<int, PriceGroup> byMainCategory,
}) => sent ?? byMainCategory[mainCategoryId];
