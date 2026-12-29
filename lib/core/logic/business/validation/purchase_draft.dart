import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:meta/meta.dart';

/// Error codes for [PurchaseDraft.validate]; the UI maps them to Arabic
/// copy.
abstract final class PurchaseDraftError {
  static const supplierRequired = 'supplier_required';
  static const itemsRequired = 'purchase_items_required';
  static const quantityInvalid = 'quantity_invalid';
  static const costRequired = 'unit_cost_required';

  /// An optional new price typed as zero.
  static const priceNotPositive = 'price_not_positive';

  /// The same code as `AmountError`, so one mapping names it.
  static const String amountInvalid = AmountError.invalid;
}

/// One purchase line as typed: a product (by [productId]) or a [barcode]
/// the server looks up, and the texts of its fields.
@immutable
final class PurchaseLineInput {
  const new({
    required this.quantity,
    required this.unitCost,
    required this.firstPrice,
    required this.secondPrice,
    this.productId,
    this.productUnitId,
    this.barcode,
  }) : assert(
         (productId == null) != (barcode == null),
         'a line has a product id or a barcode',
       );

  final int? productId;

  /// `units[].id` the quantity, cost and prices are for; null: the base
  /// unit, the product's only one, or the one [barcode] names.
  final int? productUnitId;
  final String? barcode;
  final String quantity;
  final String unitCost;
  final String firstPrice;
  final String secondPrice;
}

/// One validated line. [unitCost] is typed once and sent; the app never
/// shows it again.
@immutable
final class PurchaseDraftLine {
  const new({
    required this.quantity,
    required this.unitCost,
    this.productId,
    this.productUnitId,
    this.barcode,
    this.firstPrice,
    this.secondPrice,
  });

  final int? productId;

  /// `units[].id` the quantity, cost and prices are for; null: the base
  /// unit, the product's only one, or the one [barcode] names.
  final int? productUnitId;
  final String? barcode;
  final int quantity;
  final MoneyValue unitCost;

  /// Optional new selling prices; null keeps the product's prices.
  final MoneyValue? firstPrice;
  final MoneyValue? secondPrice;
}

/// A new purchase invoice (admin), validated and cleaned, ready for
/// `POST /purchases`. Every amount is in [currency]; the server computes
/// totals, stock and costs.
@immutable
final class PurchaseDraft {
  const new _({
    required this.supplierName,
    required this.currency,
    required this.updateCostPrice,
    required this.lines,
    this.supplierInvoiceNumber,
    this.purchasedAt,
    this.notes,
  });

  /// Field names are the Laravel keys, so server field errors land on
  /// the same fields.
  static const supplierField = 'supplier_name';
  static const supplierInvoiceField = 'supplier_invoice_number';
  static const notesField = 'notes';
  static const currencyField = 'currency';
  static const purchasedAtField = 'purchased_at';
  static const itemsField = 'items';
  static const quantityField = 'quantity';
  static const unitCostField = 'unit_cost';
  static const firstPriceField = 'first_price';
  static const secondPriceField = 'second_price';
  static const barcodeField = 'barcode';
  static const productField = 'product_id';
  static const unitField = 'product_unit_id';

  /// `items.N.field`, as Laravel names a line's field errors.
  static String lineField(int index, String field) => 'items.$index.$field';

  final String supplierName;
  final String? supplierInvoiceNumber;

  /// Null: the server uses today.
  final DateTime? purchasedAt;
  final Currency currency;
  final bool updateCostPrice;
  final String? notes;
  final List<PurchaseDraftLine> lines;

  static final _count = RegExp(r'^[0-9]{1,9}$');

  /// Trims every field and turns blank optional fields into `null`. The
  /// supplier and at least one line are required; each line needs a whole
  /// quantity of 1 or more and a unit cost above zero (USD with up to 2
  /// decimals, SYP whole); new prices are optional but, when typed, valid
  /// and above zero. Arabic-Indic digits are accepted.
  static Validated<PurchaseDraft> validate({
    required String supplierName,
    required Currency currency,
    required List<PurchaseLineInput> lines,
    String supplierInvoiceNumber = '',
    DateTime? purchasedAt,
    bool updateCostPrice = true,
    String notes = '',
  }) {
    final errors = <String, List<String>>{};
    final supplier = supplierName.trim();
    if (supplier.isEmpty) {
      errors[supplierField] = [PurchaseDraftError.supplierRequired];
    }
    if (lines.isEmpty) errors[itemsField] = [PurchaseDraftError.itemsRequired];

    // Empty optional prices are null (not sent: the price stays).
    MoneyValue? amount(String field, String text, {required bool required}) {
      switch (AmountInput.parseValue(text, currency)) {
        case Valid(value: null) when !required:
          return null;
        case Valid(:final value?) when !value.isZero:
          return value;
        case Valid() when required:
          errors[field] = [PurchaseDraftError.costRequired];
        case Valid():
          errors[field] = [PurchaseDraftError.priceNotPositive];
        case Invalid():
          errors[field] = [PurchaseDraftError.amountInvalid];
      }
      return null;
    }

    final valid = <PurchaseDraftLine>[];
    for (final (i, line) in lines.indexed) {
      final quantityText = _digits(line.quantity.trim());
      int? quantity;
      if (_count.hasMatch(quantityText) && int.parse(quantityText) > 0) {
        quantity = int.parse(quantityText);
      } else {
        errors[lineField(i, quantityField)] = [
          PurchaseDraftError.quantityInvalid,
        ];
      }
      final cost = amount(
        lineField(i, unitCostField),
        line.unitCost,
        required: true,
      );
      final first = amount(
        lineField(i, firstPriceField),
        line.firstPrice,
        required: false,
      );
      final second = amount(
        lineField(i, secondPriceField),
        line.secondPrice,
        required: false,
      );
      if (quantity != null && cost != null) {
        final barcode = line.barcode?.trim();
        valid.add(
          PurchaseDraftLine(
            productId: line.productId,
            productUnitId: line.productUnitId,
            barcode: barcode,
            quantity: quantity,
            unitCost: cost,
            firstPrice: first,
            secondPrice: second,
          ),
        );
      }
    }
    if (errors.isNotEmpty) return Invalid(errors);
    return Valid(
      PurchaseDraft._(
        supplierName: supplier,
        supplierInvoiceNumber: _orNull(supplierInvoiceNumber),
        purchasedAt: purchasedAt,
        currency: currency,
        updateCostPrice: updateCostPrice,
        notes: _orNull(notes),
        lines: List.unmodifiable(valid),
      ),
    );
  }

  /// Arabic-Indic and Persian digits to ASCII.
  static String _digits(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(rune - 0x0660 + 0x30);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(rune - 0x06F0 + 0x30);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  static String? _orNull(String value) {
    final v = value.trim();
    return v.isEmpty ? null : v;
  }
}
