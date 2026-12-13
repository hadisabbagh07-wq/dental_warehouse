import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_cubit.dart';
import 'package:material_ui/material_ui.dart';

/// One line about the last code: added (green), no stock or misread
/// (amber), lookup failed (with retry). The unknown code has its own
/// sheet, so it shows nothing here.
class ScanNoticeWidget extends StatelessWidget {
  const new({required this.notice, required this.onRetry, super.key});

  final ScanNotice? notice;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (notice) {
      null || ScanNoticeUnknown() => const SizedBox.shrink(),
      ScanNoticeAdded(:final product, :final count) => _Added(
        text: count > 1
            ? l10n.scanAddedAgain(product.name, count)
            : l10n.scanAdded(product.name),
      ),
      ScanNoticeStockLimit(:final product) => StatusBanner.notice(
        message: l10n.scanStockLimit(product.name),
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
  const new({required this.text});

  final String text;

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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.typo.label.copyWith(
                    color: colors.onSuccessTint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
