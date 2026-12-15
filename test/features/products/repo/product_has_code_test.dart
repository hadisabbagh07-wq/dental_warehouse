import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final product = fakeProducts.first.copyWith(barcode: '036000291452');

  test('a UPC-A stored as 12 digits matches its EAN-13 scan', () {
    expect(productHasCode(product, ProductCode.parse('0036000291452')), isTrue);
    expect(productHasCode(product, ProductCode.parse('036000291452')), isTrue);
  });

  test('an internal label matches only its own product', () {
    final labelled = product.copyWith(barcode: null, internalCode: 'DW-000001');
    expect(
      productHasCode(labelled, const OtherProductCode('DW-000001')),
      isTrue,
    );
    expect(
      productHasCode(labelled, const OtherProductCode('DW-000002')),
      isFalse,
    );
  });

  test('a misread never matches', () {
    expect(
      productHasCode(
        product,
        const InvalidProductCode('036000291452', InvalidCodeReason.badChecksum),
      ),
      isFalse,
    );
  });

  test('no barcode and no label matches nothing', () {
    final bare = product.copyWith(barcode: null);
    expect(productHasCode(bare, ProductCode.parse('036000291452')), isFalse);
  });
}
