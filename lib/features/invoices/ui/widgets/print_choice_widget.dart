import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';
import 'package:material_ui/material_ui.dart';

/// "بيع في المستودع", "توصيل" or "حفظ فقط", side by side, each with the
/// number of copies it prints. Disabled when [onChanged] is null.
class PrintChoiceWidget extends StatelessWidget {
  const new({required this.selected, required this.onChanged, super.key});

  final PrintChoice selected;
  final ValueChanged<PrintChoice>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: KSpacing.s8,
        children: [
          for (final choice in PrintChoice.values)
            Expanded(
              child: _Option(
                label: switch (choice) {
                  PrintChoice.warehouse => l10n.printChoiceWarehouse,
                  PrintChoice.delivery => l10n.printChoiceDelivery,
                  PrintChoice.saveOnly => l10n.saveOnly,
                },
                hint: switch (choice) {
                  PrintChoice.warehouse => l10n.copiesOne,
                  PrintChoice.delivery => l10n.copiesTwo,
                  PrintChoice.saveOnly => l10n.copiesNone,
                },
                selected: choice == selected,
                onTap: onChanged == null ? null : () => onChanged!(choice),
              ),
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const new({
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? colors.primaryTint : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(
            color: selected ? colors.primary : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: KSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(KSpacing.s8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: typo.bodyStrong.copyWith(
                      color: enabled ? colors.ink : colors.muted,
                    ),
                  ),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: typo.label.copyWith(color: colors.muted),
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
