import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class SegmentOption<T> {
  const new({required this.value, required this.label, this.enabled = true});

  final T value;
  final String label;

  /// False greys this option out and ignores taps on it; the others still
  /// work.
  final bool enabled;
}

/// Pill-shaped single choice between 2 to 4 options.
/// Disabled when [onChanged] is null; one option alone when its
/// [SegmentOption.enabled] is false.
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
      padding: const EdgeInsetsDirectional.all(KSpacing.s4),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: KRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            Flexible(
              child: _Segment(
                label: option.label,
                isSelected: option.value == selected,
                enabled: enabled && option.enabled,
                onTap: enabled && option.enabled
                    ? () => onChanged!(option.value)
                    : null,
                selectedColor: colors.surface,
                textStyle: typo.bodyStrong.copyWith(
                  color: enabled && option.enabled ? colors.ink : colors.muted,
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
            minHeight: KSpacing.minTouchTarget,
            minWidth: KSpacing.minTouchTarget + KSpacing.s16,
          ),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: KSpacing.s16,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? selectedColor : null,
            borderRadius: KRadii.pillAll,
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
