import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Shared layout for `EmptyState` and `ErrorState`: icon, title,
/// message and one action, centred.
class StateLayout extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.message,
    required this.action,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    return Padding(
      padding: const EdgeInsetsDirectional.all(KSpacing.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: KSpacing.s32 * 2,
              height: KSpacing.s32 * 2,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: KRadii.heroAll,
              ),
              child: Icon(icon, color: iconColor, size: KSpacing.s32),
            ),
          ),
          const SizedBox(height: KSpacing.s16),
          Text(title, style: typo.title, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: KSpacing.s8),
            Text(
              message!,
              style: typo.body.copyWith(color: context.colors.muted),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: KSpacing.s20),
            action!,
          ],
        ],
      ),
    );
  }
}
