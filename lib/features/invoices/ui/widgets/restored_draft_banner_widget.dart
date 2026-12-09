import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "استعدنا الفاتورة غير المحفوظة", with "بدء فاتورة جديدة" (the screen
/// asks before discarding) and a close button.
class RestoredDraftBannerWidget extends StatelessWidget {
  const new({required this.onStartNew, required this.onDismiss, super.key});

  final VoidCallback onStartNew;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.primaryTint,
          borderRadius: KRadii.cardAll,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            KSpacing.s12,
            KSpacing.s4,
            KSpacing.s4,
            KSpacing.s12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.restore_rounded, color: colors.primaryStrong),
                  const SizedBox(width: KSpacing.s8),
                  Expanded(
                    child: Text(
                      l10n.saleDraftRestored,
                      style: context.typo.bodyStrong.copyWith(
                        color: colors.primaryStrong,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    onPressed: onDismiss,
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.primaryStrong,
                    ),
                  ),
                ],
              ),
              AppButton(
                label: l10n.startNewSale,
                icon: Icons.add_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: onStartNew,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
