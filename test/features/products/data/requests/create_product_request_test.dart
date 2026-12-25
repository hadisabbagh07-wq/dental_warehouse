import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/api_fixtures.dart';

const _folder = '04_products_stock';

/// The collection's form fields, every value as text (multipart sends text).
Map<String, String> _fields(String name) => {
  for (final e
      in (apiFixture('$_folder/$name').requestBody! as Map<String, Object?>)
          .entries)
    e.key: '${e.value}',
};

void main() {
  test('USD product: the same fields as the collection example', () {
    final request = CreateProductRequest(
      name: 'حليب نان 1 (400 غ)',
      productCode: 'BABY-001',
      manufacturer: 'Nestle',
      categoryId: 12,
      barcode: '6291000009990',
      priceCurrency: MoneyCurrency.usd,
      costPrice: MoneyValue.parse('7.2', Currency.usd),
      firstPrice: MoneyValue.parse('10.5', Currency.usd),
      secondPrice: MoneyValue.parse('8.7', Currency.usd),
      initialStock: 40,
      minStockAlert: 5,
    );
    expect(request.toFields(), {
      ..._fields('create_product_with_images_usd__success_201'),
      'category_id': '12',
    });
  });

  test('SYP prices, no product code: the server makes one', () {
    final request = CreateProductRequest(
      name: 'ضماد لاصق صغير (علبة 20)',
      productCode: '  ',
      manufacturer: 'Hartmann',
      categoryId: 1,
      priceCurrency: MoneyCurrency.syp,
      costPrice: MoneyValue.parse('100', Currency.syp),
      firstPrice: MoneyValue.parse('186', Currency.syp),
      secondPrice: MoneyValue.parse('130', Currency.syp),
      initialStock: 30,
    );
    expect(
      request.toFields(),
      _fields('create_product_prices_in_syp__success_201'),
    );
    expect(request.toFields().containsKey('product_code'), isFalse);
  });
}
