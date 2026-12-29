import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// One product the scanned code may be; tapping adds it to the invoice.
class ScanCandidateWidget extends StatelessWidget {
  const new({required this.product, required this.onTap, super.key});

  final ProductModel product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: KRadii.cardAll,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(KSpacing.s12),
          child: Row(
            children: [
              ProductThumb(
                name: product.name,
                tintIndex: product.category.id,
                image: ProductThumb.imageFor(product.imageUrl),
              ),
              const SizedBox(width: KSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: typo.bodyStrong.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: KSpacing.s4),
                    Text(
                      product.productCode,
                      textDirection: TextDirection.ltr,
                      style: typo.label.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: KSpacing.s8),
                    StockBadge(
                      level: stockLevelOf(product.stockStatus),
                      quantity: product.stockQuantity,
                      amount: context.l10n.stockParts(product.stockBreakdown),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: KSpacing.s8),
              Icon(Icons.add_circle_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
