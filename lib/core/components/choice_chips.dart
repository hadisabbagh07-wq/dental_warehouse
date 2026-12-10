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
              SelectChip(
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

/// Multi-select pills with a visible label (catalog filters).
class MultiChoiceChips<T> extends StatelessWidget {
  const new({
    required this.label,
    required this.options,
    required this.selected,
    required this.onToggled,
    super.key,
  });

  final String label;
  final List<ChoiceOption<T>> options;
  final Set<T> selected;

  /// Called with the option tapped; the caller adds or removes it.
  final ValueChanged<T> onToggled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
        child: Text(
          label,
          style: context.typo.bodyStrong.copyWith(color: context.colors.ink),
        ),
      ),
      Wrap(
        spacing: KSpacing.s8,
        runSpacing: KSpacing.s8,
        children: [
          for (final option in options)
            SelectChip(
              label: option.label,
              selected: selected.contains(option.value),
              exclusive: false,
              onTap: () => onToggled(option.value),
            ),
        ],
      ),
    ],
  );
}

/// One stadium pill: 48dp tall, a check when selected. [exclusive] tells
/// screen readers it is one of a single-choice group. [icon], when set,
/// is always shown in place of the check (the invoices day chip).
class SelectChip extends StatelessWidget {
  const new({
    required this.label,
    required this.selected,
    required this.onTap,
    this.hasError = false,
    this.exclusive = true,
    this.icon,
    this.semanticsLabel,
    super.key,
  });

  final String label;
  final bool selected;
  final bool hasError;
  final VoidCallback onTap;
  final bool exclusive;
  final IconData? icon;

  /// Read instead of [label] when set.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final border = selected
        ? colors.primary
        : hasError
        ? colors.danger
        : colors.border;
    final leading = icon ?? (selected ? Icons.check_rounded : null);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      label: semanticsLabel,
      excludeSemantics: semanticsLabel != null,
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
                  if (leading != null) ...[
                    Icon(
                      leading,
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
