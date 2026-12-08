import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/design_system/components/price_text.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/money/money.dart';
import 'package:material_ui/material_ui.dart';

/// Blue gradient card for a headline figure (today's sales, a debt total).
class HeroSummaryCard extends StatelessWidget {
  const new({
    required this.title,
    required this.amount,
    this.subtitle,
    this.icon,
    this.isLoading = false,
    super.key,
  });

  final String title;
  final Money amount;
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
      padding: const EdgeInsetsDirectional.all(AppSpacing.s20),
      decoration: BoxDecoration(
        gradient: colors.heroGradient(Directionality.of(context)),
        borderRadius: AppRadii.heroAll,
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
                const SizedBox(height: AppSpacing.s8),
                if (isLoading) ...[
                  SkeletonBox(
                    width: 160,
                    height: AppSpacing.s32,
                    color: placeholder,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  SkeletonBox(width: 100, color: placeholder),
                ] else ...[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: PriceText(
                      amount,
                      size: PriceSize.large,
                      color: onHero,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: AppSpacing.s4),
                    Text(subtitle!, style: typo.label.copyWith(color: onHero)),
                  ],
                ],
              ],
            ),
          ),
          if (icon != null)
            ExcludeSemantics(
              child: Container(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                decoration: BoxDecoration(
                  color: onHero.withValues(alpha: 0.16),
                  borderRadius: AppRadii.cardAll,
                ),
                child: Icon(icon, color: onHero),
              ),
            ),
        ],
      ),
    );
  }
}
