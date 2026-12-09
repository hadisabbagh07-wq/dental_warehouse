import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:material_ui/material_ui.dart';

/// Search results while the user types: each product with its price in
/// the sale's currency and tier, at the locked rate. Tapping one (or its
/// "+") adds it; an out-of-stock product cannot be added.
class SaleSearchResultsWidget extends StatelessWidget {
  const new({
    required this.state,
    required this.currency,
    required this.tier,
    required this.rate,
    required this.onAdd,
    required this.onRetry,
    super.key,
  });

  final SaleProductSearchState state;
  final Currency currency;
  final PriceTier tier;
  final ExchangeRate rate;
  final ValueChanged<ProductModel> onAdd;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: KSpacing.s8);
    return switch (state) {
      SaleSearchIdle() => const SizedBox.shrink(),
      SaleSearchSearching() => const LoadingSkeleton(count: 3),
      SaleSearchEmpty(:final query) => EmptyState(
        icon: Icons.search_off_rounded,
        title: l10n.saleSearchNoResults(query),
        message: l10n.saleSearchNoResultsMessage,
      ),
      SaleSearchFailure(:final error) when error.type == ApiErrorType.network =>
        StatusBanner.offline(onRetry: onRetry),
      SaleSearchFailure() => StatusBanner(
        message: l10n.saleSearchError,
        onRetry: onRetry,
      ),
      SaleSearchResults(:final products, :final fromCache) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fromCache) ...[const StatusBanner.offline(), gap],
          for (final p in products) ...[
            Semantics(
              label: p.stockQuantity > 0 ? l10n.addProductToSale(p.name) : null,
              child: ProductCard(
                name: p.name,
                code: p.sku,
                price: rate.convert(p.prices.of(tier)!, currency),
                priceLabel: tier == PriceTier.student
                    ? l10n.studentPriceShort
                    : l10n.retailPriceShort,
                stockLevel: stockLevelOf(p.stockStatus),
                stockQuantity: p.stockQuantity > 0 ? p.stockQuantity : null,
                tintIndex: p.categoryId.value - 1,
                onTap: p.stockQuantity > 0 ? () => onAdd(p) : null,
                onAdd: () => onAdd(p),
              ),
            ),
            gap,
          ],
        ],
      ),
    };
  }
}
