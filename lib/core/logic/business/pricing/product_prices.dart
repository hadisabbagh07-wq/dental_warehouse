import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:meta/meta.dart';

/// A product's base prices in USD. [wholesale] is null when the server
/// left it out (users without `viewWholesalePrice`): the app never holds
/// a cost price the user may not see.
@immutable
final class ProductPrices {
  const new _(this.retail, this.student, this.wholesale);

  /// Null when a price is negative or not in USD.
  static ProductPrices? validate({
    required Money retail,
    required Money student,
    Money? wholesale,
  }) {
    bool ok(Money? m) =>
        m == null || (m.currency == Currency.usd && !m.isNegative);
    if (!ok(retail) || !ok(student) || !ok(wholesale)) return null;
    return ProductPrices._(retail, student, wholesale);
  }

  final Money retail;
  final Money student;
  final Money? wholesale;

  Money? of(PriceTier tier) => switch (tier) {
    PriceTier.retail => retail,
    PriceTier.student => student,
    PriceTier.wholesale => wholesale,
  };

  /// The same prices with the cost price removed (for caching on the
  /// device, where another user may sign in).
  ProductPrices withoutWholesale() => ProductPrices._(retail, student, null);

  @override
  bool operator ==(Object other) =>
      other is ProductPrices &&
      other.retail == retail &&
      other.student == student &&
      other.wholesale == wholesale;

  @override
  int get hashCode => Object.hash(retail, student, wholesale);

  @override
  String toString() =>
      'ProductPrices(retail: $retail, student: $student, '
      'wholesale: ${wholesale ?? '-'})';
}
