import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/business/pricing/product_prices.dart';
import 'package:meta/meta.dart';

/// What is wrong with a line. The UI maps each to Arabic copy; a line with
/// any issue blocks the save.
enum LineIssue {
  quantityBelowOne,

  /// More than the stock last seen. The server's answer is final.
  exceedsStock,
  negativePrice,

  /// Under the cost without `sellBelowCost`. Only checked when the app
  /// holds the cost (Admin); otherwise the server rejects the save.
  belowCost,
}

/// One line of a sale draft, as the user built it.
@immutable
final class InvoiceLine {
  const new({
    required this.productId,
    required this.prices,
    required this.quantity,
    required this.stockAvailable,
    this.override,
  });

  final int productId;

  /// The product's USD base prices when it was added (the snapshot). The
  /// cost is there only for users who may see it.
  final ProductPrices prices;
  final int quantity;

  /// Stock when the product was added or last refreshed.
  final int stockAvailable;

  /// A price typed for this invoice only, in the invoice currency. The
  /// product's base price never changes.
  final Money? override;
}

/// A line with its figures in the invoice currency.
@immutable
final class PricedLine {
  const new({
    required this.line,
    required this.basePrice,
    required this.unitPrice,
    required this.total,
    required this.issues,
  });

  final InvoiceLine line;

  /// The tier price in the invoice currency at the locked rate: what the
  /// line would cost without an override (shown struck through).
  final Money basePrice;
  final Money unitPrice;
  final Money total;
  final Set<LineIssue> issues;

  /// "سعر معدّل": the price differs from the base price.
  bool get overridden => unitPrice != basePrice;
}

/// The whole draft: priced lines, the total and its equivalent.
@immutable
final class InvoiceTotals {
  const new({
    required this.lines,
    required this.total,
    required this.equivalent,
  });

  final List<PricedLine> lines;

  /// In the invoice currency; what is paid or owed.
  final Money total;

  /// The total in the other currency, for display only (`≈`).
  final Money equivalent;

  /// At least one line and no line issues.
  bool get isValid => lines.isNotEmpty && lines.every((l) => l.issues.isEmpty);
}

/// Prices a sales invoice (CLAUDE.md section 1). Pure: same input, same
/// figures, no I/O. Rounding happens only in [ExchangeRate].
final class InvoiceCalculator {
  /// [tier] is retail or student; [rate] is the snapshot locked when the
  /// draft started.
  new({
    required this.currency,
    required this.tier,
    required this.rate,
    required this.permissions,
  }) {
    if (tier == PriceTier.wholesale) {
      throw ArgumentError.value(tier, 'tier', 'is not a selling tier');
    }
  }

  final Currency currency;
  final PriceTier tier;
  final ExchangeRate rate;
  final Set<Permission> permissions;

  Money _inCurrency(Money usd) => rate.convert(usd, currency);

  PricedLine price(InvoiceLine line) {
    final override = line.override;
    if (override != null && override.currency != currency) {
      throw ArgumentError(
        'Override in ${override.currency.code} on a ${currency.code} invoice.',
      );
    }
    final base = _inCurrency(line.prices.of(tier)!);
    final unit = override ?? base;
    final cost = line.prices.wholesale;
    final issues = <LineIssue>{
      if (line.quantity < 1) LineIssue.quantityBelowOne,
      if (line.quantity > line.stockAvailable) LineIssue.exceedsStock,
      if (unit.isNegative) LineIssue.negativePrice,
      if (cost != null &&
          !unit.isNegative &&
          !permissions.contains(Permission.sellBelowCost) &&
          unit < _inCurrency(cost))
        LineIssue.belowCost,
    };
    return PricedLine(
      line: line,
      basePrice: base,
      unitPrice: unit,
      total: line.quantity < 1
          ? Money.zero(currency)
          : unit.times(line.quantity),
      issues: Set.unmodifiable(issues),
    );
  }

  InvoiceTotals totals(List<InvoiceLine> lines) {
    final priced = [for (final l in lines) price(l)];
    final total = Money.sum(currency, priced.map((l) => l.total));
    final other = currency == Currency.syp ? Currency.usd : Currency.syp;
    return InvoiceTotals(
      lines: List.unmodifiable(priced),
      total: total,
      equivalent: rate.convert(total, other),
    );
  }
}
