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
    _unit(1, 1, 'قطعة', 1, fakeCatalog.first.barcode, base: true),
    _unit(2, 2, 'علبة', 10, '6291000009017'),
    _unit(3, 8, 'كرتونة', 40, null),
  ],
});

Map<String, Object?> _unit(
  int id,
  int unitId,
  String name,
  int factor,
  String? barcode, {
  bool base = false,
}) => {
  'id': id,
  'unit_id': unitId,
  'name': name,
  'factor': factor,
  'is_base': base,
  'barcode': barcode,
};
