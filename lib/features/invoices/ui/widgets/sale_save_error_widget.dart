import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_line_widget.dart';
import 'package:material_ui/material_ui.dart';

/// Why the last save failed, at the top of the payment sheet. The draft
/// and the sheet stay; each case says what to do next.
class SaleSaveErrorWidget extends StatelessWidget {
  const new({
    required this.error,
    required this.rejection,
    required this.lineNames,
    required this.onRetry,
    required this.onRefreshRate,
    this.refreshingRate = false,
    this.refreshFailed = false,
    super.key,
  });

  final ApiError error;
  final SaleRejectionModel? rejection;

  /// Names of the lines as sent, by index (the server's `lines.N`).
  final List<String> lineNames;
  final VoidCallback onRetry;
  final VoidCallback onRefreshRate;
  final bool refreshingRate;
  final bool refreshFailed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = rejection;
    if (r == null) {
      return error.type == ApiErrorType.network
          ? StatusBanner.offline(message: l10n.saleSaveOffline)
          : StatusBanner(message: l10n.saleSaveFailed, onRetry: onRetry);
    }
    if (r.rateChanged) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatusBanner(
            message: refreshFailed
                ? l10n.refreshSaleRateFailed
                : l10n.saleRateChanged,
          ),
          const SizedBox(height: KSpacing.s8),
          AppButton(
            label: l10n.refreshSaleRate,
            icon: Icons.currency_exchange_rounded,
            variant: AppButtonVariant.secondary,
            isLoading: refreshingRate,
            onPressed: onRefreshRate,
          ),
        ],
      );
    }
    final colors = context.colors;
    final typo = context.typo;
    final lines = [
      for (final MapEntry(key: i, value: problems) in r.lines.entries)
        for (final p in problems)
          l10n.saleLineRejected(
            i < lineNames.length ? lineNames[i] : '#${i + 1}',
            saleLineProblemText(l10n, p),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lines.isNotEmpty) ...[
          StatusBanner(message: l10n.saleLinesRejected),
          for (final line in lines)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                top: KSpacing.s8,
                start: KSpacing.s12,
              ),
              child: Text(
                line,
                style: typo.label.copyWith(color: colors.danger),
              ),
            ),
        ],
        if (r.paidInvalid) StatusBanner(message: l10n.salePaidRejected),
        if (r.customerRequired)
          StatusBanner(message: l10n.customerRequiredForDebt),
        if (lines.isEmpty && !r.paidInvalid && !r.customerRequired)
          StatusBanner(message: l10n.saleSaveFailed, onRetry: onRetry),
      ],
    );
  }
}
