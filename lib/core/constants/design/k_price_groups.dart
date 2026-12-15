import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';

/// Main category id → price group, used until Laravel sends
/// `category.price_group` (ADR-0005). Saleh fills this map with the real
/// main-category ids; a main category that is not listed shows all four
/// prices.
abstract final class KPriceGroups {
  static const Map<int, PriceGroup> byMainCategory = {
    // For example: 1: PriceGroup.pharmacy, 9: PriceGroup.dental,
  };
}
