import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// The unit a line or card is sold in ("علبة"); tapping it opens the choice
/// of another one. Only the name when [onTap] is null (a single unit).
class UnitButton extends StatelessWidget {
  const new({
    required this.unit,
    required this.onTap,
    this.enabled = true,
    super.key,
  });

  final String unit;
  final VoidCallback? onTap;

  /// False greys it out while a change is on its way or offline.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tap = onTap;
    final color = !enabled || tap == null ? colors.muted : colors.primaryStrong;
    final name = Text(unit, style: context.typo.label.copyWith(color: color));
    if (tap == null) return name;
    return Semantics(
      button: true,
      enabled: enabled,
      label: context.l10n.unitChange(unit),
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.pillAll,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? tap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: KSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: KSpacing.s12,
                end: KSpacing.s8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  name,
                  Icon(
                    Icons.expand_more_rounded,
                    size: KSpacing.s20,
                    color: color,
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
