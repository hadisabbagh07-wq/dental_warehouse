import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/product_prices.dart';

/// The three base prices of a product (CLAUDE.md section 1).
/// `wholesale` is the cost price, visible only with `viewWholesalePrice`.
enum PriceTier { retail, student, wholesale }

/// The tiers a user may see, in display order.
List<PriceTier> visibleTiers(Set<Permission> permissions) => [
  PriceTier.retail,
  PriceTier.student,
  if (permissions.contains(Permission.viewWholesalePrice)) PriceTier.wholesale,
];

/// A USD base price shown in [currency]. SYP goes through
/// [ExchangeRate.toSyp], the one rounding point. Without a [rate] the
/// price stays in USD: better a correct dollar price than a wrong lira one.
Money priceIn(Money usd, Currency currency, ExchangeRate? rate) =>
    currency == Currency.syp && rate != null ? rate.toSyp(usd) : usd;

/// One price to show: its tier and its USD base amount.
typedef ShownPrice = ({PriceTier tier, Money usd});

/// The prices a user sees on a product, in display order. Wholesale needs
/// both `viewWholesalePrice` and a cost price from the server: a missing
/// permission hides it even if a cost price somehow arrived.
List<ShownPrice> shownPrices(
  ProductPrices prices,
  Set<Permission> permissions,
) => [
  for (final tier in visibleTiers(permissions))
    if (prices.of(tier) case final usd?) (tier: tier, usd: usd),
];
