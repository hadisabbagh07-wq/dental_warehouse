import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

/// The details page while it loads: the shape of the header, the price
/// cards and the stock card.
class ProductDetailsSkeletonWidget extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final thumb = context.widthPercent(28);
    return Semantics(
      label: context.l10n.loading,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: thumb, height: thumb),
                const SizedBox(width: KSpacing.s16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SkeletonLine(widthFactor: 0.9),
                      SizedBox(height: KSpacing.s8),
                      SkeletonLine(widthFactor: 0.5),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: KSpacing.s24),
            for (var i = 0; i < 3; i++) ...[
              const SizedBox(height: KSpacing.s12),
              const SkeletonBox(
                height: KSpacing.s32 * 2,
                borderRadius: KRadii.cardAll,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
