import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

PurchaseLineInput _line({
  int? productId = 1,
  String? barcode,
  String quantity = '10',
  String unitCost = '0.55',
  String first = '',
  String second = '',
}) => PurchaseLineInput(
  productId: productId,
  barcode: barcode,
  quantity: quantity,
  unitCost: unitCost,
  firstPrice: first,
  secondPrice: second,
);

Validated<PurchaseDraft> _validate({
  String supplier = 'شركة الأمل',
  String supplierInvoice = '',
  DateTime? purchasedAt,
  Currency currency = Currency.usd,
  bool updateCostPrice = true,
  String notes = '',
  List<PurchaseLineInput>? lines,
}) => PurchaseDraft.validate(
  supplierName: supplier,
  supplierInvoiceNumber: supplierInvoice,
  purchasedAt: purchasedAt,
  currency: currency,
  updateCostPrice: updateCostPrice,
  notes: notes,
  lines: lines ?? [_line()],
);

Map<String, List<String>> _errors(Validated<PurchaseDraft> v) =>
    (v as Invalid<PurchaseDraft>).fieldErrors;

void main() {
  test('a valid purchase: trimmed, exact amounts, blanks are null', () {
    final d = _validate(
      supplier: '  شركة الأمل  ',
      supplierInvoice: ' A-7781 ',
      purchasedAt: DateTime(2026, 12, 17),
      notes: '   ',
      lines: [
        _line(quantity: ' ١٠٠ '),
        _line(
          productId: null,
          barcode: ' 6291000000356 ',
          unitCost: '10.5',
          first: '16',
          second: '14.50',
        ),
      ],
    ).valueOrNull!;
    expect(d.supplierName, 'شركة الأمل');
    expect(d.supplierInvoiceNumber, 'A-7781');
    expect(d.purchasedAt, DateTime(2026, 12, 17));
    expect(d.notes, isNull);
    expect(d.updateCostPrice, isTrue);
    expect(d.currency, Currency.usd);
    final [a, b] = d.lines;
    expect(a.productId, 1);
    expect(a.barcode, isNull);
    expect(a.quantity, 100);
    expect(a.unitCost, MoneyValue.parse('0.55', Currency.usd));
    expect(a.firstPrice, isNull);
    expect(a.secondPrice, isNull);
    expect(b.productId, isNull);
    expect(b.barcode, '6291000000356');
    expect(b.unitCost, MoneyValue.parse('10.50', Currency.usd));
    expect(b.firstPrice, MoneyValue.parse('16', Currency.usd));
    expect(b.secondPrice, MoneyValue.parse('14.5', Currency.usd));
  });

  test('a blank supplier and no lines', () {
    expect(_errors(_validate(supplier: '  ', lines: [])), {
      PurchaseDraft.supplierField: [PurchaseDraftError.supplierRequired],
      PurchaseDraft.itemsField: [PurchaseDraftError.itemsRequired],
    });
  });

  test('line errors are keyed like Laravel: items.N.field', () {
    final e = _errors(
      _validate(
        lines: [
          _line(),
          _line(quantity: '0', unitCost: ''),
          _line(quantity: '2.5', unitCost: '0', first: 'x', second: '0'),
        ],
      ),
    );
    expect(e, {
      'items.1.quantity': [PurchaseDraftError.quantityInvalid],
      'items.1.unit_cost': [PurchaseDraftError.costRequired],
      'items.2.quantity': [PurchaseDraftError.quantityInvalid],
      'items.2.unit_cost': [PurchaseDraftError.costRequired],
      'items.2.first_price': [PurchaseDraftError.amountInvalid],
      'items.2.second_price': [PurchaseDraftError.priceNotPositive],
    });
    expect(
      PurchaseDraft.lineField(2, PurchaseDraft.unitCostField),
      'items.2.unit_cost',
    );
  });

  test('pounds are whole: a SYP cost with decimals is invalid', () {
    expect(
      _errors(
        _validate(
          currency: Currency.syp,
          lines: [_line(unitCost: '7150.5')],
        ),
      ),
      {
        'items.0.unit_cost': [PurchaseDraftError.amountInvalid],
      },
    );
    final ok = _validate(
      currency: Currency.syp,
      lines: [_line(unitCost: '7,150')],
    ).valueOrNull!;
    expect(ok.lines.single.unitCost, MoneyValue.parse('7150', Currency.syp));
  });

  test('a line needs a product id or a barcode', () {
    expect(
      () => PurchaseLineInput(
        quantity: '1',
        unitCost: '1',
        firstPrice: '',
        secondPrice: '',
      ),
      throwsA(isA<AssertionError>()),
    );
  });

  test('update_cost_price can be turned off', () {
    expect(
      _validate(updateCostPrice: false).valueOrNull!.updateCostPrice,
      isFalse,
    );
  });
}
