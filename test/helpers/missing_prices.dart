import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';

/// A product like the fake catalog's first one, without its [missing]
/// prices: named in `missing_prices` and sent as 0, as Laravel does.
ProductModel productMissing(
  Set<PriceTier> missing, {
  required int id,
  required String name,
}) {
  final json = fakeCatalog.first.toJson();
  final prices = json['prices']! as Map<String, Object?>;
  final sent = {
    for (final tier in PriceTier.values)
      tier.name: missing.contains(tier)
          ? {'usd': 0, 'syp': 0}
          : prices[tier.name],
  };
  return ProductModel.fromJson({
    ...json,
    'id': id,
    'name': name,
    'product_code': 'MISS-$id',
    'barcode': '$id',
    'missing_prices': [for (final t in missing) t.name],
    'prices': sent,
  });
}

/// "طبيب" set, "طالب" missing.
final ProductModel secondMissing = productMissing(
  {PriceTier.second},
  id: 911,
  name: 'مرآة فحص قياس 4',
);

/// "طبيب" missing, "طالب" set.
final ProductModel firstMissing = productMissing(
  {PriceTier.first},
  id: 912,
  name: 'مسبر لثوي مدرّج',
);

/// No price at all: it cannot be sold.
final ProductModel bothMissing = productMissing(
  {PriceTier.first, PriceTier.second},
  id: 913,
  name: 'ملقط قطن معقوف',
);

final List<ProductModel> missingPriceProducts = [
  secondMissing,
  firstMissing,
  bothMissing,
];
