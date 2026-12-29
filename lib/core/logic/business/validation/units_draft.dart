import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:meta/meta.dart';

/// Error codes for [UnitsDraft.validate]; the UI maps them to Arabic copy.
abstract final class UnitsDraftError {
  static const unitRequired = 'unit_required';
  static const unitRepeated = 'unit_repeated';
  static const factorInvalid = 'unit_factor_invalid';
  static const factorRepeated = 'unit_factor_repeated';
  static const barcodeRepeated = 'unit_barcode_repeated';
}

/// One packaging unit as typed: its unit of measure and how many base units
/// it holds. Blank prices: not set yet, so it cannot be sold at them.
@immutable
final class UnitRow {
  const new({
    this.key = 0,
    this.unitId,
    this.factor = '',
    this.firstPrice = '',
    this.secondPrice = '',
    this.barcode = '',
  });

  /// Tells rows apart on screen.
  final int key;
  final int? unitId;
  final String factor;
  final String firstPrice;
  final String secondPrice;
  final String barcode;

  UnitRow copyWith({
    int? unitId,
    String? factor,
    String? firstPrice,
    String? secondPrice,
    String? barcode,
  }) => UnitRow(
    key: key,
    unitId: unitId ?? this.unitId,
    factor: factor ?? this.factor,
    firstPrice: firstPrice ?? this.firstPrice,
    secondPrice: secondPrice ?? this.secondPrice,
    barcode: barcode ?? this.barcode,
  );

  @override
  bool operator ==(Object other) =>
      other is UnitRow &&
      other.key == key &&
      other.unitId == unitId &&
      other.factor == factor &&
      other.firstPrice == firstPrice &&
      other.secondPrice == secondPrice &&
      other.barcode == barcode;

  @override
  int get hashCode =>
      Object.hash(key, unitId, factor, firstPrice, secondPrice, barcode);
}

/// One validated unit, ready for `units[]` of a product. The base unit has
/// factor 1 and no prices or barcode here: they are the product's own.
@immutable
final class UnitDefinition {
  const new({
    required this.unitId,
    required this.factor,
    this.firstPrice,
    this.secondPrice,
    this.barcode,
  });

  const new base(this.unitId)
    : factor = 1,
      firstPrice = null,
      secondPrice = null,
      barcode = null;

  final int unitId;
  final int factor;
  final MoneyValue? firstPrice;
  final MoneyValue? secondPrice;
  final String? barcode;

  bool get isBase => factor == 1;

  @override
  bool operator ==(Object other) =>
      other is UnitDefinition &&
      other.unitId == unitId &&
      other.factor == factor &&
      other.firstPrice == firstPrice &&
      other.secondPrice == secondPrice &&
      other.barcode == barcode;

  @override
  int get hashCode =>
      Object.hash(unitId, factor, firstPrice, secondPrice, barcode);
}

/// The units of a product as typed: the [base] one (null: not chosen) and up
/// to [maxExtra] bigger ones.
@immutable
final class UnitsDraft {
  const new({this.base, this.extra = const []});

  /// The base unit and two more.
  static const maxExtra = 2;

  final int? base;
  final List<UnitRow> extra;

  /// One more bigger unit, empty.
  UnitsDraft added() => UnitsDraft(
    base: base,
    extra: [
      ...extra,
      UnitRow(key: extra.fold(0, (k, r) => r.key > k ? r.key : k) + 1),
    ],
  );

  UnitsDraft withBase(int base) => UnitsDraft(base: base, extra: extra);

  UnitsDraft replaced(UnitRow row) => UnitsDraft(
    base: base,
    extra: [
      for (final r in extra)
        if (r.key == row.key) row else r,
    ],
  );

  UnitsDraft without(int key) => UnitsDraft(
    base: base,
    extra: [
      for (final r in extra)
        if (r.key != key) r,
    ],
  );

  bool get isEmpty => base == null && extra.isEmpty;

  static final _factor = RegExp(r'^[0-9]{1,6}$');

  /// The server's key of a field: the base unit is `units.0`, the first
  /// bigger one `units.1`.
  static String fieldOf(int index, String field) => 'units.$index.$field';

  static const unitField = 'unit_id';
  static const factorField = 'factor';
  static const firstField = 'first_price';
  static const secondField = 'second_price';
  static const barcodeField = 'barcode';

  /// A product without units answers an empty list. Otherwise the base unit
  /// is required, every unit of measure and factor is used once, a factor is
  /// 2 or more, and prices are in [currency] (blank or zero: not set).
  /// [productBarcode] is the base unit's.
  Validated<List<UnitDefinition>> validate({
    required Currency currency,
    String? productBarcode,
  }) {
    if (isEmpty) return const Valid([]);
    final errors = <String, List<String>>{};
    void fail(int index, String field, String code) =>
        errors[fieldOf(index, field)] = [code];
    if (base == null) fail(0, unitField, UnitsDraftError.unitRequired);
    final units = {?base};
    final factors = <int>{};
    final barcodes = {?productBarcode};
    final definitions = [if (base case final base?) UnitDefinition.base(base)];
    for (final (i, row) in extra.indexed) {
      final index = i + 1;
      final unitId = row.unitId;
      if (unitId == null) {
        fail(index, unitField, UnitsDraftError.unitRequired);
      } else if (!units.add(unitId)) {
        fail(index, unitField, UnitsDraftError.unitRepeated);
      }
      final text = ProductDraft.asciiDigits(row.factor.trim());
      final factor = _factor.hasMatch(text) ? int.parse(text) : 0;
      if (factor < 2) {
        fail(index, factorField, UnitsDraftError.factorInvalid);
      } else if (!factors.add(factor)) {
        fail(index, factorField, UnitsDraftError.factorRepeated);
      }
      MoneyValue? price(String field, String typed) {
        switch (AmountInput.parseValue(typed, currency)) {
          case Valid(:final value):
            return value == null || value.isZero ? null : value;
          case Invalid():
            fail(index, field, ProductDraftError.amountInvalid);
            return null;
        }
      }

      final first = price(firstField, row.firstPrice);
      final second = price(secondField, row.secondPrice);
      final barcode = ProductDraft.cleanBarcode(row.barcode);
      if (barcode != null && !barcodes.add(barcode)) {
        fail(index, barcodeField, UnitsDraftError.barcodeRepeated);
      }
      definitions.add(
        UnitDefinition(
          unitId: unitId ?? 0,
          factor: factor,
          firstPrice: first,
          secondPrice: second,
          barcode: barcode,
        ),
      );
    }
    return errors.isEmpty ? Valid(definitions) : Invalid(errors);
  }

  @override
  bool operator ==(Object other) =>
      other is UnitsDraft &&
      other.base == base &&
      other.extra.length == extra.length &&
      other.extra.indexed.every((e) => e.$2 == extra[e.$1]);

  @override
  int get hashCode => Object.hash(base, Object.hashAll(extra));
}
