import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';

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
