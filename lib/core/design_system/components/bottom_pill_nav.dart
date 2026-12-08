import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class PillNavItem {
  const new({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Dark floating pill navigation with a blue "+" action beside it.
/// The selected item shows its label; the others show their icon only
/// and are named for screen readers.
class BottomPillNav extends StatelessWidget {
  const new({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.onAction,
    this.actionLabel,
    super.key,
  });

  final List<PillNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onAction;

  /// Defaults to "إنشاء فاتورة جديدة".
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final action = actionLabel ?? context.l10n.createInvoice;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.all(AppSpacing.s16),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.s4),
              decoration: BoxDecoration(
                color: colors.navBackground,
                borderRadius: AppRadii.pillAll,
                boxShadow: context.elevation.nav,
                border: Border.all(
                  color: colors.border.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  for (final (i, item) in items.indexed)
                    _NavButton(
                      item: item,
                      selected: i == currentIndex,
                      onTap: () => onSelected(i),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Tooltip(
            message: action,
            child: Semantics(
              button: true,
              label: action,
              enabled: onAction != null,
              excludeSemantics: true,
              child: SizedBox.square(
                dimension: AppSpacing.minTouchTarget + AppSpacing.s8,
                child: Material(
                  color: onAction == null ? colors.surfaceAlt : colors.primary,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  elevation: 0,
                  child: InkWell(
                    onTap: onAction,
                    child: Icon(
                      Icons.add_rounded,
                      size: AppSpacing.s32 - AppSpacing.s4,
                      color: onAction == null ? colors.muted : colors.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const new({required this.item, required this.selected, required this.onTap});

  final PillNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.navForeground : colors.navForegroundMuted;
    const iconSize = AppSpacing.s24 - 2;
    final style = context.typo.label.copyWith(
      color: fg,
      fontWeight: FontWeight.w600,
    );
    final content = LayoutBuilder(
      builder: (context, constraints) {
        // Show the label only when it fits whole; a clipped "ال..." reads
        // worse than the icon alone (the label is still announced).
        final painter = TextPainter(
          text: TextSpan(text: item.label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final needed = iconSize + AppSpacing.s8 + painter.width;
        painter.dispose();
        final showLabel = selected && needed <= constraints.maxWidth;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(item.icon, color: fg, size: iconSize),
            if (showLabel) ...[
              const SizedBox(width: AppSpacing.s8 - 2),
              Flexible(
                child: Text(
                  item.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: style,
                ),
              ),
            ],
          ],
        );
      },
    );
    return Expanded(
      flex: selected ? 5 : 2,
      child: Tooltip(
        message: selected ? '' : item.label,
        child: Semantics(
          button: true,
          selected: selected,
          label: item.label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: AppSpacing.minTouchTarget,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.s8,
              ),
              decoration: BoxDecoration(
                color: selected ? colors.primaryFill : null,
                borderRadius: AppRadii.pillAll,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
