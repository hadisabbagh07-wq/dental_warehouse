import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:meta/meta.dart';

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

/// Why a new unit price needs the admin's attention before it is sent.
@immutable
sealed class PriceWarning {
  const new();
}

/// More than [largeDiscountThresholdPercent] below the list price: ask,
/// never block.
final class LargeDiscount extends PriceWarning {
  const new(this.percent);

  /// Whole percent below the list price, rounded down.
  final int percent;

  @override
  bool operator ==(Object other) =>
      other is LargeDiscount && other.percent == percent;

  @override
  int get hashCode => percent.hashCode;
}

/// Below the lowest price the product's own maximum discount allows. The
/// server would refuse it (`below_min_price`), so it is not sent.
final class BelowMinPrice extends PriceWarning {
  const new({required this.min, required this.maxPercent});

  /// The server's lowest price, in the currency of the typed price.
  final MoneyValue min;

  /// The product's maximum discount, 0 to 100.
  final num maxPercent;

  @override
  bool operator ==(Object other) =>
      other is BelowMinPrice &&
      other.min == min &&
      other.maxPercent == maxPercent;

  @override
  int get hashCode => Object.hash(min, maxPercent);
}

/// The one rule for a new unit [price] (CLAUDE.md §1, ADR-0008): a product
/// with its own maximum discount is checked against the server's lowest
/// price [min] and nothing else; any other product gets the 25% warning
/// against its [list] price.
PriceWarning? priceWarning({
  required MoneyValue list,
  required MoneyValue price,
  MoneyValue? min,
  num? maxPercent,
}) {
  if (min != null && maxPercent != null && min.currency == price.currency) {
    return price.isLessThan(min)
        ? BelowMinPrice(min: min, maxPercent: maxPercent)
        : null;
  }
  final percent = largeDiscountPercent(list: list, price: price);
  return percent == null ? null : LargeDiscount(percent);
}
