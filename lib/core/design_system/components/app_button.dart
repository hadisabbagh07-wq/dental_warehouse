import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

enum AppButtonVariant { primary, dark, secondary, ghost }

/// The app's button. The label says exactly what happens ("حفظ وطباعة").
///
/// Disabled when [onPressed] is null. While [isLoading] it shows a spinner,
/// keeps its size and ignores taps.
class AppButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;

  /// Fill the available width.
  final bool expand;

  bool get _enabled => onPressed != null && !isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final disabled = onPressed == null;
    final (background, foreground) = switch (variant) {
      _ when disabled && variant == AppButtonVariant.ghost => (
        null,
        colors.muted,
      ),
      _ when disabled => (colors.surfaceAlt, colors.muted),
      AppButtonVariant.primary => (colors.primaryFill, colors.onPrimary),
      AppButtonVariant.dark => (colors.darkButton, colors.onDarkButton),
      AppButtonVariant.secondary => (colors.primaryTint, colors.primaryStrong),
      AppButtonVariant.ghost => (null, colors.primaryStrong),
    };
    final textStyle = context.typo.bodyStrong.copyWith(color: foreground);

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          SizedBox.square(
            dimension: AppSpacing.s20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: foreground,
            ),
          )
        else if (icon != null)
          Icon(icon, size: AppSpacing.s20, color: foreground),
        if (isLoading || icon != null) const SizedBox(width: AppSpacing.s8),
        Flexible(
          child: Text(
            label,
            style: textStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: label,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSpacing.minTouchTarget + AppSpacing.s4,
          minWidth: AppSpacing.minTouchTarget,
        ),
        child: Material(
          color: background ?? Colors.transparent,
          borderRadius: AppRadii.cardAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.s20,
                vertical: AppSpacing.s12,
              ),
              child: Center(widthFactor: 1, heightFactor: 1, child: content),
            ),
          ),
        ),
      ),
    );
  }
}
