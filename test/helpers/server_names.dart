import 'package:dental_warehouse/core/data/models/product_model.dart';

/// [product] as a server that names the two prices itself sends it: the
/// names sit on the main category (`first_price_label`,
/// `second_price_label`).
ProductModel serverNamed(
  ProductModel product, {
  required String? first,
  required String? second,
}) {
  final json = product.toJson();
  final category = product.category.toJson();
  final main = product.category.parent?.toJson() ?? category;
  main['first_price_label'] = first;
  main['second_price_label'] = second;
  if (!identical(main, category)) category['parent'] = main;
  return ProductModel.fromJson({
    ...json,
    'category': category,
    'prices': product.prices.toJson(),
  });
}
