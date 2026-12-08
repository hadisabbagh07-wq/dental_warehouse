import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Gently pulsing placeholder. Static when the user turned on reduce
/// motion (`MediaQuery.disableAnimations`).
class SkeletonBox extends StatefulWidget {
  const new({
    this.width,
    this.height = AppSpacing.s16,
    this.borderRadius = AppRadii.thumbAll,
    this.color,
    super.key,
  });

  final double? width;
  final double height;
  final BorderRadius borderRadius;

  /// Defaults to the theme's surfaceAlt.
  final Color? color;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.55,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _pulse,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.color ?? context.colors.surfaceAlt,
          borderRadius: widget.borderRadius,
        ),
      ),
    );
  }
}

/// One line of text-sized skeleton.
class SkeletonLine extends StatelessWidget {
  const new({this.widthFactor = 1, super.key});

  final double widthFactor;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: widthFactor,
    child: const SkeletonBox(height: AppSpacing.s12),
  );
}

/// Placeholder with the shape of a `ProductCard`.
class ProductCardSkeleton extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: AppRadii.cardAll,
        border: Border.all(color: context.colors.border),
      ),
      child: const Row(
        children: [
          SkeletonBox(width: 56, height: 56),
          SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLine(widthFactor: 0.8),
                SizedBox(height: AppSpacing.s8),
                SkeletonLine(widthFactor: 0.45),
                SizedBox(height: AppSpacing.s12),
                SkeletonLine(widthFactor: 0.3),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A list of [count] product card skeletons, announced once as loading.
class LoadingSkeleton extends StatelessWidget {
  const new({this.count = 4, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.s12),
              const ProductCardSkeleton(),
            ],
          ],
        ),
      ),
    );
  }
}
