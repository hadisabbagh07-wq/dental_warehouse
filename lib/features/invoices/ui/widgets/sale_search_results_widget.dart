import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/line_price_tier.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';
import 'package:material_ui/material_ui.dart';

/// Search results while the user types: each product with the server's
/// price for the sale's tier, in the shown currency (display only: the
/// draft prices the line). Tapping one (or its "+") adds it; an
/// out-of-stock product cannot be added.
class SaleSearchResultsWidget extends StatelessWidget {
  const new({
    required this.state,
    required this.currency,
    required this.customerType,
    required this.onAdd,
    required this.onRetry,
    super.key,
  });

  final SaleProductSearchState state;
  final Currency currency;

  /// The sale's customer type (null: walk-in): each product shows the
  /// price a new line will start on (`tierFor`).
  final CustomerType? customerType;
  final ValueChanged<ProductModel> onAdd;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: KSpacing.s8);
    PriceTier tierOf(ProductModel p) => tierFor(p.priceLabels, customerType);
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
                code: p.productCode,
                tierPrices: [
                  (
                    label: l10n.tierShort(p.priceLabels, tierOf(p)),
                    value: p.prices.of(tierOf(p)).inCurrency(currency),
                  ),
                ],
                stockLevel: stockLevelOf(p.stockStatus),
                stockQuantity: p.stockQuantity > 0 ? p.stockQuantity : null,
                tintIndex: p.category.id,
                image: ProductThumb.imageFor(p.imageUrl),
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
