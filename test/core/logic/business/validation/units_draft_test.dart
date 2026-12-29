import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

Validated<List<UnitDefinition>> _check(
  UnitsDraft draft, {
  Currency currency = Currency.usd,
}) => draft.validate(currency: currency, productBarcode: 'P-1');

void main() {
  test('no units is valid: the product is sold in a single unit', () {
    expect(const UnitsDraft().isEmpty, isTrue);
    expect(_check(const UnitsDraft()).valueOrNull, isEmpty);
  });

  test('a base unit and a box, cleaned', () {
    final units = _check(
      const UnitsDraft(
        base: 1,
        extra: [
          UnitRow(
            unitId: 2,
            factor: ' ١٠ ',
            firstPrice: '90.5',
            barcode: ' ٦٢٩1 ',
          ),
        ],
      ),
    ).valueOrNull!;
    expect(units, [
      const UnitDefinition.base(1),
      UnitDefinition(
        unitId: 2,
        factor: 10,
        firstPrice: MoneyValue.parse('90.5', Currency.usd),
        barcode: '6291',
      ),
    ]);
    expect(units.first.isBase, isTrue);
    expect(units.last.isBase, isFalse);
  });

  test('a price of zero is no price', () {
    final units = _check(
      const UnitsDraft(
        base: 1,
        extra: [UnitRow(unitId: 2, factor: '5', firstPrice: '0')],
      ),
    ).valueOrNull!;
    expect(units.last.firstPrice, isNull);
  });

  test('each wrong field has its error under the server key', () {
    final errors = _check(
      const UnitsDraft(
        extra: [
          UnitRow(factor: '1', firstPrice: 'x', barcode: 'P-1'),
          UnitRow(key: 1, unitId: 2, factor: '2.5', secondPrice: '1.234'),
        ],
      ),
    ).errors;
    expect(errors, {
      'units.0.unit_id': [UnitsDraftError.unitRequired],
      'units.1.unit_id': [UnitsDraftError.unitRequired],
      'units.1.factor': [UnitsDraftError.factorInvalid],
      'units.1.first_price': [ProductDraftError.amountInvalid],
      'units.1.barcode': [UnitsDraftError.barcodeRepeated],
      'units.2.factor': [UnitsDraftError.factorInvalid],
      'units.2.second_price': [ProductDraftError.amountInvalid],
    });
  });

  test('a unit, a factor and a barcode are used once', () {
    final errors = _check(
      const UnitsDraft(
        base: 1,
        extra: [
          UnitRow(unitId: 1, factor: '10', barcode: 'B'),
          UnitRow(key: 1, unitId: 2, factor: '10', barcode: 'B'),
        ],
      ),
    ).errors;
    expect(errors, {
      'units.1.unit_id': [UnitsDraftError.unitRepeated],
      'units.2.factor': [UnitsDraftError.factorRepeated],
      'units.2.barcode': [UnitsDraftError.barcodeRepeated],
    });
  });

  test('rows are added, changed and removed by their key', () {
    var draft = const UnitsDraft(base: 1).added().added();
    expect(draft.extra.map((r) => r.key), [1, 2]);
    draft = draft.replaced(draft.extra.last.copyWith(factor: '40'));
    expect(draft.extra.map((r) => r.factor), ['', '40']);
    draft = draft.without(1).withBase(3);
    expect(
      draft,
      const UnitsDraft(base: 3, extra: [UnitRow(key: 2, factor: '40')]),
    );
    expect(draft.hashCode, isNot(const UnitsDraft(base: 3).hashCode));
    expect(draft.added().extra.last.key, 3);
  });
}
