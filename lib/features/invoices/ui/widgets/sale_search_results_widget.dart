import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/stock_status.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_state.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:material_ui/material_ui.dart';

/// Search results while the user types, in the shown currency (display
/// only: the draft prices the line). A product the device knows shows the
/// price a new line starts on, under its category's price name; a search
/// result alone shows the one price the server sent, under the server's
/// name. Tapping one (or its "+") adds it; a product that is out of stock or
/// has no price cannot be added.
class SaleSearchResultsWidget extends StatelessWidget {
  const new({
    required this.state,
    required this.currency,
    required this.onAdd,
    required this.onRetry,
    super.key,
  });

  final SaleProductSearchState state;
  final Currency currency;

  final ValueChanged<ProductHit> onAdd;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: KSpacing.s8);
    ({String label, MoneyValue? value}) priceOf(ProductHit hit) =>
        switch (hit) {
          KnownProductHit(:final product) => (
            label: l10n.tierShort(
              product.priceLabels,
              product.startTier ?? PriceTier.first,
            ),
            value: switch (product.startTier) {
              final tier? => product.prices.of(tier).inCurrency(currency),
              null => null,
            },
          ),
          SearchOnlyHit(:final item) => (
            label: l10n.tierShort(item.priceLabels, item.price.tier),
            value: item.priceMissing
                ? null
                : item.price.pair.inCurrency(currency),
          ),
        };
    int tintOf(ProductHit hit) => switch (hit) {
      KnownProductHit(:final product) => product.category.id,
      SearchOnlyHit(:final item) => item.id,
    };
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
      SaleSearchResults(:final hits, :final fromCache) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fromCache) ...[const StatusBanner.offline(), gap],
          for (final p in hits) ...[
            Semantics(
              label: _canAdd(p) ? l10n.addProductToSale(p.name) : null,
              child: ProductCard(
                name: p.name,
                code: p.productCode,
                tierPrices: [priceOf(p)],
                stockLevel: stockLevelOf(_stockOf(p)),
                stockQuantity: p.stockQuantity > 0 ? p.stockQuantity : null,
                stockAmount: l10n.stockParts(p.stockBreakdown),
                tintIndex: tintOf(p),
                image: ProductThumb.imageFor(p.imageUrl),
                onTap: _canAdd(p) ? () => onAdd(p) : null,
                onAdd: () => onAdd(p),
                canAdd: _canAdd(p),
              ),
            ),
            gap,
          ],
        ],
      ),
    };
  }
}

bool _canAdd(ProductHit hit) =>
    hit.stockQuantity > 0 &&
    (hit.units.length > 1
        ? hit.units.any((u) => u.startTier != null)
        : hit.startTier != null);

StockStatus _stockOf(ProductHit hit) => switch (hit) {
  KnownProductHit(:final product) => product.stockStatus,
  SearchOnlyHit(:final item) => item.stockStatus,
};
