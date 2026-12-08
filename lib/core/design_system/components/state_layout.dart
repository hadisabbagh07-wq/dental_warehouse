import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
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
      padding: const EdgeInsetsDirectional.all(AppSpacing.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: AppSpacing.s32 * 2,
              height: AppSpacing.s32 * 2,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: AppRadii.heroAll,
              ),
              child: Icon(icon, color: iconColor, size: AppSpacing.s32),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(title, style: typo.title, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              message!,
              style: typo.body.copyWith(color: context.colors.muted),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppSpacing.s20),
            action!,
          ],
        ],
      ),
    );
  }
}
