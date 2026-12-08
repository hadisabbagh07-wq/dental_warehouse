import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class SegmentOption<T> {
  const new({required this.value, required this.label});

  final T value;
  final String label;
}

/// Pill-shaped single choice between 2 to 4 options.
/// Disabled when [onChanged] is null.
class SegmentedSwitch<T> extends StatelessWidget {
  const new({
    required this.options,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  /// Two to four options.
  final List<SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final enabled = onChanged != null;
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            Flexible(
              child: _Segment(
                label: option.label,
                isSelected: option.value == selected,
                enabled: enabled,
                onTap: enabled ? () => onChanged!(option.value) : null,
                selectedColor: colors.surface,
                textStyle: typo.bodyStrong.copyWith(
                  color: enabled ? colors.ink : colors.muted,
                ),
                shadow: option.value == selected
                    ? context.elevation.card
                    : null,
                border: option.value == selected
                    ? Border.all(color: colors.border)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const new({
    required this.label,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
    required this.selectedColor,
    required this.textStyle,
    required this.shadow,
    required this.border,
  });

  final String label;
  final bool isSelected;
  final bool enabled;
  final VoidCallback? onTap;
  final Color selectedColor;
  final TextStyle textStyle;
  final List<BoxShadow>? shadow;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
            minWidth: AppSpacing.minTouchTarget + AppSpacing.s16,
          ),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.s16,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? selectedColor : null,
            borderRadius: AppRadii.pillAll,
            boxShadow: shadow,
            border: border,
          ),
          child: Text(
            label,
            style: textStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
