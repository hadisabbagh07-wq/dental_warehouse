import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Blue gradient card for a headline figure (today's sales, a debt total).
class HeroSummaryCard extends StatelessWidget {
  const new({
    required this.title,
    required Money this.amount,
    this.subtitle,
    this.icon,
    this.isLoading = false,
    super.key,
  }) : value = null;

  /// A server amount (one side of a `MoneyPair`), shown as sent.
  const new value({
    required this.title,
    required MoneyValue this.value,
    this.subtitle,
    this.icon,
    this.isLoading = false,
    super.key,
  }) : amount = null;

  final String title;
  final Money? amount;
  final MoneyValue? value;
  final String? subtitle;
  final IconData? icon;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final onHero = colors.onHero;
    final placeholder = onHero.withValues(alpha: 0.25);
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.all(KSpacing.s20),
      decoration: BoxDecoration(
        gradient: colors.heroGradient(Directionality.of(context)),
        borderRadius: KRadii.heroAll,
        boxShadow: context.elevation.hero,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: typo.label.copyWith(color: onHero)),
                const SizedBox(height: KSpacing.s8),
                if (isLoading) ...[
                  SkeletonBox(
                    width: 160,
                    height: KSpacing.s32,
                    color: placeholder,
                  ),
                  const SizedBox(height: KSpacing.s8),
                  SkeletonBox(width: 100, color: placeholder),
                ] else ...[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: amount != null
                        ? PriceText(
                            amount!,
                            size: PriceSize.large,
                            color: onHero,
                          )
                        : PriceText.value(
                            value!,
                            size: PriceSize.large,
                            color: onHero,
                          ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: KSpacing.s4),
                    Text(subtitle!, style: typo.label.copyWith(color: onHero)),
                  ],
                ],
              ],
            ),
          ),
          if (icon != null)
            ExcludeSemantics(
              child: Container(
                width: KSpacing.minTouchTarget,
                height: KSpacing.minTouchTarget,
                decoration: BoxDecoration(
                  color: onHero.withValues(alpha: 0.16),
                  borderRadius: KRadii.cardAll,
                ),
                child: Icon(icon, color: onHero),
              ),
            ),
        ],
      ),
    );
  }
}
