import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the filter sheet; a badge shows how many filters are on.
class FilterButtonWidget extends StatelessWidget {
  const new({required this.count, required this.onPressed, super.key});

  final int count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final active = count > 0;
    const size = KSpacing.minTouchTarget + KSpacing.s4;
    return Semantics(
      container: true,
      label: active ? l10n.filtersActiveCount(count) : null,
      child: Badge(
        isLabelVisible: active,
        label: Text('$count'),
        backgroundColor: colors.primary,
        textColor: colors.onPrimary,
        child: IconButton(
          onPressed: onPressed,
          tooltip: l10n.filtersAction,
          constraints: const BoxConstraints.tightFor(width: size, height: size),
          style: IconButton.styleFrom(
            backgroundColor: active ? colors.primaryTint : colors.surfaceAlt,
            shape: const RoundedRectangleBorder(borderRadius: KRadii.cardAll),
          ),
          icon: Icon(
            Icons.tune_rounded,
            color: active ? colors.primaryStrong : colors.ink,
          ),
        ),
      ),
    );
  }
}
