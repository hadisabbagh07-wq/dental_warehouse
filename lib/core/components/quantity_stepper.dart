import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// − value + control. The caller owns [value]; buttons disable at the
/// bounds. Disabled entirely when [onChanged] is null.
class QuantityStepper extends StatelessWidget {
  const new({
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max,
    this.unit,
    super.key,
  });

  final int value;
  final int min;
  final int? max;

  /// The unit counted, after the number: "2 علبة".
  final String? unit;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final change = onChanged;
    final canDecrease = change != null && value > min;
    final canIncrease = change != null && (max == null || value < max!);
    final text = l10n.quantityIn(unit, value);
    return Semantics(
      label: unit == null ? l10n.quantityValue(value) : text,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceAlt,
          borderRadius: KRadii.cardAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepButton(
              icon: Icons.add_rounded,
              tooltip: l10n.increaseQuantity,
              onPressed: canIncrease ? () => change(value + 1) : null,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: KSpacing.s32),
              child: ExcludeSemantics(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: context.typo.price.copyWith(
                    color: change == null ? colors.muted : colors.ink,
                  ),
                ),
              ),
            ),
            _StepButton(
              icon: Icons.remove_rounded,
              tooltip: l10n.decreaseQuantity,
              onPressed: canDecrease ? () => change(value - 1) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      constraints: const BoxConstraints.tightFor(
        width: KSpacing.minTouchTarget,
        height: KSpacing.minTouchTarget,
      ),
      icon: Icon(
        icon,
        color: onPressed == null ? colors.muted : colors.primaryStrong,
      ),
    );
  }
}
