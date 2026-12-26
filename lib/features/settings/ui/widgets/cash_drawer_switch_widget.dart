import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/settings/ui/widgets/admin_only_note_widget.dart';
import 'package:material_ui/material_ui.dart';

/// "فتح درج النقود بعد الطباعة", and when that happens. Read-only when
/// [onChanged] is null: it then says that the manager changes it.
class CashDrawerSwitchWidget extends StatelessWidget {
  const new({required this.value, required this.onChanged, super.key});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: KRadii.cardAll,
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.printerDrawerLabel,
                    style: typo.bodyStrong.copyWith(color: colors.ink),
                  ),
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    l10n.printerDrawerHint,
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                  if (onChanged == null) ...[
                    const SizedBox(height: KSpacing.s8),
                    const AdminOnlyNoteWidget(),
                  ],
                ],
              ),
            ),
            const SizedBox(width: KSpacing.s12),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
