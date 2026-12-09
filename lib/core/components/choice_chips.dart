import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// One option of [ChoiceChips].
typedef ChoiceOption<T> = ({T value, String label});

/// Single-select pills with a visible label and an error line, like
/// `AppTextField`. Used for the customer type, later for categories.
class ChoiceChips<T> extends StatelessWidget {
  const new({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.errorText,
    super.key,
  });

  final String label;
  final List<ChoiceOption<T>> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final error = errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
          child: Text(
            label,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
        ),
        Wrap(
          spacing: KSpacing.s8,
          runSpacing: KSpacing.s8,
          children: [
            for (final option in options)
              _Chip(
                label: option.label,
                selected: option.value == selected,
                hasError: error != null,
                onTap: () => onSelected(option.value),
              ),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: KSpacing.s8),
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: KSpacing.s16 + KSpacing.s4,
                    color: colors.onDangerTint,
                  ),
                  const SizedBox(width: KSpacing.s8),
                  Expanded(
                    child: Text(
                      error,
                      style: typo.label.copyWith(color: colors.onDangerTint),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const new({
    required this.label,
    required this.selected,
    required this.hasError,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool hasError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final border = selected
        ? colors.primary
        : hasError
        ? colors.danger
        : colors.border;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? colors.primaryTint : colors.surface,
        shape: StadiumBorder(
          side: BorderSide(color: border, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: KSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: KSpacing.s16,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(
                      Icons.check_rounded,
                      size: KSpacing.s16 + KSpacing.s4,
                      color: colors.primaryStrong,
                    ),
                    const SizedBox(width: KSpacing.s4),
                  ],
                  Text(
                    label,
                    style: context.typo.label.copyWith(
                      color: selected ? colors.primaryStrong : colors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
