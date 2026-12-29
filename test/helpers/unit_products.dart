import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';

/// Product 1 sold by the piece, the box of 10 and the carton of 40 (v15):
/// 43 pieces in stock, no barcode on the carton yet.
final ProductModel unitProduct = ProductModel.fromJson({
  ...fakeCatalog.first.toJson(),
  'stock_quantity': 43,
  'stock_breakdown': const [
    {'name': 'كرتونة', 'qty': 1},
    {'name': 'قطعة', 'qty': 3},
  ],
  'units': [
    _unit(
      1,
      1,
      'قطعة',
      1,
      fakeCatalog.first.barcode,
      base: true,
      prices: fakeCatalog.first.toJson()['prices'],
    ),
    _unit(2, 2, 'علبة', 10, '6291000009016', prices: _box),
    // Only its first price is set.
    _unit(3, 8, 'كرتونة', 40, null, prices: _carton, missing: ['second']),
  ],
});

const _box = {
  'first': {'usd': 90, 'syp': 1170000},
  'second': {'usd': 70, 'syp': 910000},
};
const _carton = {
  'first': {'usd': 340, 'syp': 4420000},
  'second': {'usd': 0, 'syp': 0},
};

Map<String, Object?> _unit(
  int id,
  int unitId,
  String name,
  int factor,
  String? barcode, {
  required Object? prices,
  bool base = false,
  List<String> missing = const [],
}) => {
  'prices': prices,
  'missing_prices': missing,
  'id': id,
  'unit_id': unitId,
  'name': name,
  'factor': factor,
  'is_base': base,
  'barcode': barcode,
};
