import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:meta/meta.dart';

/// An amount of money in one currency, as whole minor units.
///
/// Never uses `double`. Mixing currencies in arithmetic or comparison is a
/// programmer error and throws [ArgumentError]. Convert with `ExchangeRate`.
@immutable
final class Money implements Comparable<Money> {
  const new(this.minorUnits, this.currency);

  const new usdCents(int cents) : this(cents, Currency.usd);

  const new syp(int lira) : this(lira, Currency.syp);

  const new zero(Currency currency) : this(0, currency);

  /// Adds [amounts], which must all be in [currency].
  factory sum(Currency currency, Iterable<Money> amounts) =>
      amounts.fold(Money.zero(currency), (total, m) => total + m);

  final int minorUnits;
  final Currency currency;

  bool get isZero => minorUnits == 0;
  bool get isNegative => minorUnits < 0;
  bool get isPositive => minorUnits > 0;

  Money operator +(Money other) {
    _checkSameCurrency(other);
    return Money(minorUnits + other.minorUnits, currency);
  }

  Money operator -(Money other) {
    _checkSameCurrency(other);
    return Money(minorUnits - other.minorUnits, currency);
  }

  Money operator -() => Money(-minorUnits, currency);

  /// Multiplies by a whole, non-negative quantity (for example line qty).
  Money times(int quantity) {
    if (quantity < 0) {
      throw ArgumentError.value(quantity, 'quantity', 'must not be negative');
    }
    return Money(minorUnits * quantity, currency);
  }

  bool operator <(Money other) => compareTo(other) < 0;
  bool operator <=(Money other) => compareTo(other) <= 0;
  bool operator >(Money other) => compareTo(other) > 0;
  bool operator >=(Money other) => compareTo(other) >= 0;

  @override
  int compareTo(Money other) {
    _checkSameCurrency(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  void _checkSameCurrency(Money other) {
    if (other.currency != currency) {
      throw ArgumentError(
        'Cannot combine ${currency.code} with ${other.currency.code}; '
        'convert with ExchangeRate first.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  /// Debug text only. Use `MoneyFormatter` for anything a user sees.
  @override
  String toString() => 'Money($minorUnits ${currency.code} minor)';
}
