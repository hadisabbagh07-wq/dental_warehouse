import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_cubit.dart';
import 'package:material_ui/material_ui.dart';

/// One line about the last code: added (green, with "تراجع"), taken off
/// again, refused or misread (amber), lookup failed (with retry). The
/// unknown code and the candidates have their own sheets, so they show
/// nothing here.
class ScanNoticeWidget extends StatelessWidget {
  const new({
    required this.notice,
    required this.onRetry,
    required this.onUndo,
    super.key,
  });

  final ScanNotice? notice;
  final VoidCallback onRetry;

  /// Null while a code is on its way.
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (notice) {
      null ||
      ScanNoticeUnknown() ||
      ScanNoticeChoose() ||
      ScanNoticeChooseUnit() => const SizedBox.shrink(),
      ScanNoticeAdded(:final name, :final onInvoice, :final unit) => _Added(
        text: unit != null
            ? l10n.scanAdded('$name (${l10n.quantityIn(unit, onInvoice)})')
            : onInvoice > 1
            ? l10n.scanAddedAgain(name, onInvoice)
            : l10n.scanAdded(name),
        onUndo: onUndo,
      ),
      ScanNoticeUndone(:final name) => StatusBanner.notice(
        message: l10n.scanUndone(name),
      ),
      ScanNoticeRefused(:final error) => StatusBanner.notice(
        message: l10n.errorMessage(error),
      ),
      ScanNoticeMisread() => StatusBanner.notice(message: l10n.scanMisread),
      ScanNoticeFailed(:final error)
          when error.type == ApiErrorType.network ||
              error.type == ApiErrorType.timeout =>
        StatusBanner.offline(message: l10n.scanLookupOffline, onRetry: onRetry),
      ScanNoticeFailed() => StatusBanner(
        message: l10n.scanLookupError,
        onRetry: onRetry,
      ),
    };
  }
}

class _Added extends StatelessWidget {
  const new({required this.text, required this.onUndo});

  final String text;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.successTint,
          borderRadius: KRadii.cardAll,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: KSpacing.s12,
            vertical: KSpacing.s12,
          ),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: KSpacing.s20,
                color: colors.onSuccessTint,
              ),
              const SizedBox(width: KSpacing.s8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.typo.label.copyWith(
                    color: colors.onSuccessTint,
                  ),
                ),
              ),
              const SizedBox(width: KSpacing.s8),
              AppButton(
                label: context.l10n.scanUndo,
                icon: Icons.undo_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: onUndo,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
