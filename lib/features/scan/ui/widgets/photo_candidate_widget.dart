import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/data/models/photo_recognition_model.dart';
import 'package:material_ui/material_ui.dart';

/// One product the photo may show. Tapping chooses it (a radio choice);
/// the screen's button confirms.
class PhotoCandidateWidget extends StatelessWidget {
  const new({
    required this.candidate,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final PhotoCandidateModel candidate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final product = candidate.product;
    final code = product.barcode;
    final image = product.imageUrl;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(
            color: selected ? colors.primary : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductThumb(
                  name: product.name,
                  tintIndex: product.category.id,
                  image: ProductThumb.imageFor(image),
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
                        [product.productCode, ?code].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: typo.label.copyWith(color: colors.muted),
                      ),
                      const SizedBox(height: KSpacing.s8),
                      Wrap(
                        spacing: KSpacing.s8,
                        runSpacing: KSpacing.s4,
                        children: [
                          _ConfidenceChip(candidate.confidence),
                          StockBadge(
                            level: stockLevelOf(product.stockStatus),
                            quantity: product.stockQuantity,
                            amount: context.l10n.stockParts(
                              product.stockBreakdown,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: KSpacing.s8),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? colors.primary : colors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How sure the match is, in words (never a bare percentage).
class _ConfidenceChip extends StatelessWidget {
  const new(this.confidence);

  final RecognitionConfidence confidence;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final (background, foreground, label) = switch (confidence) {
      RecognitionConfidence.high => (
        colors.primaryTint,
        colors.primaryStrong,
        l10n.photoConfidenceHigh,
      ),
      RecognitionConfidence.medium => (
        colors.surfaceAlt,
        colors.ink,
        l10n.photoConfidenceMedium,
      ),
      RecognitionConfidence.low => (
        colors.surfaceAlt,
        colors.muted,
        l10n.photoConfidenceLow,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: KRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KSpacing.s8,
          vertical: KSpacing.s4,
        ),
        child: Text(
          label,
          style: context.typo.label.copyWith(color: foreground),
        ),
      ),
    );
  }
}
