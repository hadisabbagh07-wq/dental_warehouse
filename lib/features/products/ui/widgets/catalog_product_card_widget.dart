import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:material_ui/material_ui.dart';

/// A catalog row: retail and student prices in the chosen currency (SYP
/// needs a [rate]; without one they stay in USD). Never wholesale.
class CatalogProductCardWidget extends StatelessWidget {
  const new({
    required this.product,
    required this.currency,
    required this.rate,
    required this.tintIndex,
    this.onTap,
    super.key,
  });

  final ProductModel product;
  final Currency currency;
  final ExchangeRate? rate;
  final int tintIndex;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prices = product.prices;
    return ProductCard(
      name: product.name,
      code: product.sku,
      price: priceIn(prices.retail, currency, rate),
      priceLabel: l10n.retailPriceShort,
      otherTier: (
        label: l10n.studentPriceShort,
        price: priceIn(prices.student, currency, rate),
      ),
      stockLevel: stockLevelOf(product.stockStatus),
      stockQuantity: product.stockQuantity > 0 ? product.stockQuantity : null,
      tintIndex: tintIndex,
      onTap: onTap,
    );
  }
}

/// The badge level for a stock status.
StockLevel stockLevelOf(StockStatus status) => switch (status) {
  StockStatus.inStock => StockLevel.inStock,
  StockStatus.low => StockLevel.low,
  StockStatus.out => StockLevel.out,
};
