import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

Validated<ProductDraft> _validate({
  String name = 'Composite A2',
  int? categoryId = 11,
  Currency currency = Currency.usd,
  String cost = '10',
  String first = '15.50',
  String second = '14',
  String productCode = '',
  String barcode = '',
  String manufacturer = '',
  String description = '',
  String initialStock = '',
  String minStockAlert = '',
}) => ProductDraft.validate(
  name: name,
  categoryId: categoryId,
  currency: currency,
  costPrice: cost,
  firstPrice: first,
  secondPrice: second,
  productCode: productCode,
  barcode: barcode,
  manufacturer: manufacturer,
  description: description,
  initialStock: initialStock,
  minStockAlert: minStockAlert,
);

Map<String, List<String>> _errors(Validated<ProductDraft> v) =>
    (v as Invalid<ProductDraft>).fieldErrors;

void main() {
  test('a valid product: trimmed, exact amounts, blanks are null', () {
    final d = _validate(
      name: '  Composite A2 ',
      productCode: ' ',
      barcode: ' 629100 ',
      initialStock: '٢٠',
    ).valueOrNull!;
    expect(d.name, 'Composite A2');
    expect(d.categoryId, 11);
    expect(d.currency, Currency.usd);
    expect(d.costPrice, MoneyValue.parse('10', Currency.usd));
    expect(d.firstPrice, MoneyValue.parse('15.50', Currency.usd));
    expect(d.secondPrice, MoneyValue.parse('14', Currency.usd));
    expect(d.productCode, isNull);
    expect(d.barcode, '629100');
    expect(d.manufacturer, isNull);
    expect(d.initialStock, 20);
    expect(d.minStockAlert, isNull);
  });

  test('SYP amounts are whole, grouped text accepted', () {
    final d = _validate(
      currency: Currency.syp,
      cost: '120,000',
      first: '١٥٠٬٠٠٠',
      second: '140000',
    ).valueOrNull!;
    expect(d.firstPrice, MoneyValue.parse('150000', Currency.syp));
    expect(
      _errors(
        _validate(currency: Currency.syp, cost: '1.5', first: '1', second: '1'),
      ),
      {
        ProductDraft.costField: [ProductDraftError.amountInvalid],
      },
    );
  });

  test('a barcode is kept as the scanner reads it', () {
    String? clean(String typed) =>
        _validate(barcode: typed).valueOrNull!.barcode;
    expect(clean('036000291452'), '0036000291452', reason: 'UPC-A');
    expect(clean('٦٢٩١٠٠٠٠٠٠٠١٣'), '6291000000013');
    expect(clean('WH-77'), 'WH-77');
    expect(clean(''), isNull);
  });

  test('name, category and the three prices are required', () {
    expect(
      _errors(
        _validate(name: ' ', categoryId: null, cost: '', first: '', second: ''),
      ),
      {
        ProductDraft.nameField: [ProductDraftError.nameRequired],
        ProductDraft.categoryField: [ProductDraftError.categoryRequired],
        ProductDraft.costField: [ProductDraftError.priceRequired],
        ProductDraft.firstField: [ProductDraftError.priceRequired],
        ProductDraft.secondField: [ProductDraftError.priceRequired],
      },
    );
  });

  test('a zero price is required too; bad text is invalid', () {
    expect(_errors(_validate(first: '0', second: 'abc', cost: '1.234')), {
      ProductDraft.firstField: [ProductDraftError.priceRequired],
      ProductDraft.secondField: [ProductDraftError.amountInvalid],
      ProductDraft.costField: [ProductDraftError.amountInvalid],
    });
  });

  test('stock fields: whole numbers of zero or more', () {
    expect(_errors(_validate(initialStock: '-1', minStockAlert: '2.5')), {
      ProductDraft.initialStockField: [ProductDraftError.countInvalid],
      ProductDraft.minStockAlertField: [ProductDraftError.countInvalid],
    });
    expect(_validate(initialStock: '0').valueOrNull!.initialStock, 0);
  });

  test('field names are the Laravel keys', () {
    expect(ProductDraft.costField, 'cost_price');
    expect(ProductDraft.firstField, 'first_price');
    expect(ProductDraft.secondField, 'second_price');
    expect(ProductDraft.categoryField, 'category_id');
    expect(ProductDraft.productCodeField, 'product_code');
    expect(ProductDraft.initialStockField, 'initial_stock');
    expect(ProductDraft.minStockAlertField, 'min_stock_alert');
  });
}
