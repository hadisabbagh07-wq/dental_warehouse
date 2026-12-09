import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

enum AppButtonVariant {
  primary,
  dark,
  secondary,
  ghost,

  /// Destructive actions (delete): red text on the danger tint (AA in both
  /// themes, the stock-badge pair).
  danger,
}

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
      AppButtonVariant.danger => (colors.dangerTint, colors.onDangerTint),
    };
    final textStyle = context.typo.bodyStrong.copyWith(color: foreground);

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          SizedBox.square(
            dimension: KSpacing.s20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: foreground,
            ),
          )
        else if (icon != null)
          Icon(icon, size: KSpacing.s20, color: foreground),
        if (isLoading || icon != null) const SizedBox(width: KSpacing.s8),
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
          minHeight: KSpacing.minTouchTarget + KSpacing.s4,
          minWidth: KSpacing.minTouchTarget,
        ),
        child: Material(
          color: background ?? Colors.transparent,
          borderRadius: KRadii.cardAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: KSpacing.s20,
                vertical: KSpacing.s12,
              ),
              child: Center(widthFactor: 1, heightFactor: 1, child: content),
            ),
          ),
        ),
      ),
    );
  }
}
