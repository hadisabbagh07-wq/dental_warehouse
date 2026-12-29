import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:material_ui/material_ui.dart';

/// A catalog row: the product's photo (or initials), name, product code,
/// the prices of its price group in the chosen currency, and stock.
class CatalogProductCardWidget extends StatelessWidget {
  const new({
    required this.product,
    required this.currency,
    required this.tintIndex,
    this.onTap,
    this.action,
    this.soldOut = false,
    super.key,
  });

  final ProductModel product;
  final Currency currency;
  final int tintIndex;
  final VoidCallback? onTap;

  /// Adds the product to the open invoice.
  final Widget? action;

  /// Nothing is left, though the list was read when some was.
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final image = product.imageUrl;
    return ProductCard(
      name: product.name,
      code: product.productCode,
      tierPrices: [
        for (final p in product.shownPrices)
          (
            label: l10n.tierShort(product.priceLabels, p.tier),
            value: p.price?.inCurrency(currency),
          ),
      ],
      stockLevel: soldOut ? StockLevel.out : stockLevelOf(product.stockStatus),
      stockQuantity: !soldOut && product.stockQuantity > 0
          ? product.stockQuantity
          : null,
      stockAmount: soldOut ? null : l10n.stockParts(product.stockBreakdown),
      tintIndex: tintIndex,
      image: ProductThumb.imageFor(image),
      onTap: onTap,
      action: action,
    );
  }
}
