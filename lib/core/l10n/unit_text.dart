import 'package:dental_warehouse/core/data/models/product_unit_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/stock/unit_words.dart';

/// Quantities with their unit, in one place.
extension UnitText on AppLocalizations {
  /// "2 علبة", "4 علب"; the number alone for a product without units.
  String quantityIn(String? unit, int count) =>
      unit == null ? '$count' : unitQuantity(count, unitWord(unit, count));

  /// The stock split by the server: "4 علب و3 قطع". Null when it is empty (a
  /// product without units, or nothing left).
  String? stockParts(List<StockPartModel> parts) {
    final shown = [
      for (final part in parts)
        if (part.qty != 0) quantityIn(part.name, part.qty),
    ];
    return shown.isEmpty ? null : shown.reduceRight(unitAnd);
  }

  /// "كمامات طبية (علبة)"; the name alone for a product without units.
  String itemInUnit(String name, String? unit) =>
      unit == null ? name : '$name ($unit)';
}

extension on List<String> {
  String reduceRight(String Function(String first, String rest) join) =>
      sublist(
        0,
        length - 1,
      ).reversed.fold(last, (rest, part) => join(part, rest));
}
