import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';

/// Like "منتج تجريبي 2": the fake catalog's first product (585,000 ل.س,
/// $45) with a 10% maximum discount on the first price and none on the
/// second.
final ProductModel maxDiscountProduct = ProductModel.fromJson({
  ...fakeCatalog.first.toJson(),
  'id': 921,
  'name': 'مادة طبعات سيليكون',
  'product_code': 'MAX-921',
  'barcode': '921',
  'first_max_discount_percent': 10,
  'second_max_discount_percent': null,
  'min_prices': const {
    'first': {'usd': 40.5, 'syp': 526500},
    'second': null,
  },
});
