import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "يغيّرها المدير", under a setting that a worker sees but cannot change.
class AdminOnlyNoteWidget extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        Icons.lock_outline_rounded,
        size: KSpacing.s16,
        color: context.colors.muted,
      ),
      const SizedBox(width: KSpacing.s4),
      Expanded(
        child: Text(
          context.l10n.printerAdminOnly,
          style: context.typo.label.copyWith(color: context.colors.muted),
        ),
      ),
    ],
  );
}
