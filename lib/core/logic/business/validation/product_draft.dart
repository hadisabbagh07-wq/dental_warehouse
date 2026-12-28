import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:meta/meta.dart';

/// Error codes for [ProductDraft.validate]; the UI maps them to Arabic
/// copy.
abstract final class ProductDraftError {
  static const nameRequired = 'product_name_required';

  /// The same code as `AmountError`, so one mapping names it.
  static const categoryRequired = 'category_required';
  static const priceRequired = 'price_required';
  static const String amountInvalid = AmountError.invalid;
  static const countInvalid = 'count_invalid';

  /// The barcode belongs to another product (the server says which).
  static const barcodeTaken = 'barcode_taken';
}

/// A new product (admin), validated and cleaned, ready for
/// `POST /products`. The cost is typed once and sent; it is never shown
/// afterwards. Prices are in [currency]; the server converts SYP prices.
@immutable
final class ProductDraft {
  const new _({
    required this.name,
    required this.categoryId,
    required this.currency,
    required this.costPrice,
    required this.firstPrice,
    required this.secondPrice,
    this.productCode,
    this.barcode,
    this.manufacturer,
    this.description,
    this.initialStock,
    this.minStockAlert,
  });

  /// Field names are the Laravel keys, so server field errors land on
  /// the same fields.
  static const nameField = 'name';
  static const categoryField = 'category_id';
  static const costField = 'cost_price';
  static const firstField = 'first_price';
  static const secondField = 'second_price';
  static const productCodeField = 'product_code';
  static const barcodeField = 'barcode';
  static const manufacturerField = 'manufacturer';
  static const descriptionField = 'description';
  static const initialStockField = 'initial_stock';
  static const minStockAlertField = 'min_stock_alert';

  final String name;
  final int categoryId;
  final Currency currency;
  final MoneyValue costPrice;
  final MoneyValue firstPrice;
  final MoneyValue secondPrice;

  /// Null: the server makes one (`P-00027`).
  final String? productCode;
  final String? barcode;
  final String? manufacturer;
  final String? description;
  final int? initialStock;
  final int? minStockAlert;

  static final _count = RegExp(r'^[0-9]{1,9}$');

  /// Trims every field and turns blank optional fields into `null`. The
  /// three prices are required and above zero (USD with up to 2
  /// decimals, SYP whole); stock counts are whole numbers of zero or more.
  /// Arabic-Indic digits are accepted.
  static Validated<ProductDraft> validate({
    required String name,
    required int? categoryId,
    required Currency currency,
    required String costPrice,
    required String firstPrice,
    required String secondPrice,
    String productCode = '',
    String barcode = '',
    String manufacturer = '',
    String description = '',
    String initialStock = '',
    String minStockAlert = '',
  }) {
    final errors = <String, List<String>>{};
    final cleanName = name.trim();
    if (cleanName.isEmpty) errors[nameField] = [ProductDraftError.nameRequired];
    if (categoryId == null) {
      errors[categoryField] = [ProductDraftError.categoryRequired];
    }
    MoneyValue? price(String field, String text) {
      switch (AmountInput.parseValue(text, currency)) {
        case Valid(:final value?) when !value.isZero:
          return value;
        case Valid():
          errors[field] = [ProductDraftError.priceRequired];
        case Invalid():
          errors[field] = [ProductDraftError.amountInvalid];
      }
      return null;
    }

    int? count(String field, String text) {
      final clean = asciiDigits(text.trim());
      if (clean.isEmpty) return null;
      if (!_count.hasMatch(clean)) {
        errors[field] = [ProductDraftError.countInvalid];
        return null;
      }
      return int.parse(clean);
    }

    final cost = price(costField, costPrice);
    final first = price(firstField, firstPrice);
    final second = price(secondField, secondPrice);
    final stock = count(initialStockField, initialStock);
    final alert = count(minStockAlertField, minStockAlert);
    if (errors.isNotEmpty ||
        categoryId == null ||
        cost == null ||
        first == null ||
        second == null) {
      return Invalid(errors);
    }
    return Valid(
      ProductDraft._(
        name: cleanName,
        categoryId: categoryId,
        currency: currency,
        costPrice: cost,
        firstPrice: first,
        secondPrice: second,
        productCode: _orNull(productCode),
        barcode: cleanBarcode(barcode),
        manufacturer: _orNull(manufacturer),
        description: _orNull(description),
        initialStock: stock,
        minStockAlert: alert,
      ),
    );
  }

  /// Arabic-Indic and Persian digits to ASCII.
  static String asciiDigits(String raw) {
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

  /// The same text the scanner gives for this barcode, so a product added
  /// by typing is found by scanning.
  static String? cleanBarcode(String value) {
    final v = _orNull(asciiDigits(value));
    return v == null ? null : ProductCode.parse(v).value;
  }

  static String? _orNull(String value) {
    final v = value.trim();
    return v.isEmpty ? null : v;
  }
}
