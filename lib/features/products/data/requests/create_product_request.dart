import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:meta/meta.dart';

/// The text fields of `POST /products` (admin, `multipart/form-data`;
/// docs/api_contract.md "Products"). The optional photos go as `images[]`
/// file parts next to these fields.
///
/// [costPrice] is entered here and sent once; the app never shows a cost
/// afterwards (CLAUDE.md section 1). Prices are in [priceCurrency]; the
/// server converts SYP prices.
@immutable
final class CreateProductRequest {
  const new({
    required this.name,
    required this.categoryId,
    required this.priceCurrency,
    required this.costPrice,
    required this.firstPrice,
    required this.secondPrice,
    this.productCode,
    this.manufacturer,
    this.barcode,
    this.description,
    this.initialStock,
    this.minStockAlert,
    this.images = const [],
    this.units = const [],
    this.recognitionTexts = const [],
  });

  /// The validated form (`ProductDraft.validate`).
  factory fromDraft(
    ProductDraft d, {
    List<PickedPhoto> images = const [],
    List<UnitDefinition> units = const [],
    List<String> recognitionTexts = const [],
  }) => CreateProductRequest(
    name: d.name,
    categoryId: d.categoryId,
    priceCurrency: MoneyCurrency.of(d.currency),
    costPrice: d.costPrice,
    firstPrice: d.firstPrice,
    secondPrice: d.secondPrice,
    productCode: d.productCode,
    manufacturer: d.manufacturer,
    barcode: d.barcode,
    description: d.description,
    initialStock: d.initialStock,
    minStockAlert: d.minStockAlert,
    images: images,
    units: units,
    recognitionTexts: recognitionTexts,
  );

  final String name;
  final int categoryId;
  final MoneyCurrency priceCurrency;
  final MoneyValue costPrice;
  final MoneyValue firstPrice;
  final MoneyValue secondPrice;

  /// Empty: the server makes one (`P-00027`).
  final String? productCode;
  final String? manufacturer;
  final String? barcode;
  final String? description;
  final int? initialStock;
  final int? minStockAlert;

  /// Optional product photos, the main one first (`images[]`).
  final List<PickedPhoto> images;

  /// The packaging units, the base one first; empty: a single unit.
  final List<UnitDefinition> units;

  /// What is printed on the box, for recognizing the product by photo.
  final List<String> recognitionTexts;

  /// The multipart text fields, with the exact Laravel keys. Amounts go as
  /// their exact decimal text; empty optional fields are left out.
  Map<String, String> toFields() => {
    'name': name,
    'category_id': '$categoryId',
    'price_currency': priceCurrency.name,
    'cost_price': costPrice.toDecimalString(),
    'first_price': firstPrice.toDecimalString(),
    'second_price': secondPrice.toDecimalString(),
    'product_code': ?_text(productCode),
    'manufacturer': ?_text(manufacturer),
    'barcode': ?_text(barcode),
    'description': ?_text(description),
    if (initialStock case final v?) 'initial_stock': '$v',
    if (minStockAlert case final v?) 'min_stock_alert': '$v',
    for (final (i, unit) in units.indexed) ...{
      'units[$i][unit_id]': '${unit.unitId}',
      'units[$i][factor]': '${unit.factor}',
      'units[$i][is_base]': unit.isBase ? '1' : '0',
      'units[$i][first_price]': ?unit.firstPrice?.toDecimalString(),
      'units[$i][second_price]': ?unit.secondPrice?.toDecimalString(),
      'units[$i][barcode]': ?unit.barcode,
    },
    for (final (i, text) in recognitionTexts.indexed)
      '${RecognitionTexts.field}[$i]': text,
  };

  static String? _text(String? value) {
    final v = value?.trim();
    return v == null || v.isEmpty ? null : v;
  }
}
