import 'package:dental_warehouse/core/logic/business/money/money_value.dart';

/// Above this many percent below the list price, a new unit price asks
/// for a confirmation ("خصم كبير").
const largeDiscountThresholdPercent = 25;

/// How far [price] lies below [list], in whole percent rounded down, when
/// it is **more than** [largeDiscountThresholdPercent] below; otherwise
/// null (no warning).
///
/// The one named exception to "no maths in lib/" (CLAUDE.md §5,
/// ADR-0006): it compares two server values on their exact integer units
/// and produces no amount. Null as well for a list price of zero or less,
/// or for two currencies.
int? largeDiscountPercent({
  required MoneyValue list,
  required MoneyValue price,
}) {
  if (list.currency != price.currency || list.units <= 0) return null;
  final cut = list.units - price.units;
  if (cut * 100 <= list.units * largeDiscountThresholdPercent) return null;
  return cut * 100 ~/ list.units;
}
