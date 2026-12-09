import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:material_ui/material_ui.dart';

/// The credit-limit warning of the payment sheet (D2). Never blocks the
/// save. The limit and the amount over show only when the server sent
/// them, which it does for `viewDebts` (Admin); a Worker sees the text.
class CreditWarningWidget extends StatelessWidget {
  const new({required this.check, super.key});

  final CreditCheck check;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const formatter = MoneyFormatter();
    return switch (check) {
      CreditCheckNone() || CreditCheckOk() => const SizedBox.shrink(),
      CreditCheckChecking() => StatusBanner.notice(
        message: l10n.creditChecking,
      ),
      CreditCheckUnavailable() => StatusBanner.notice(
        message: l10n.creditUnavailable,
      ),
      CreditCheckExceeded(:final limit?, :final over?) => StatusBanner.notice(
        message: [
          l10n.creditExceeded,
          // Each amount isolated left-to-right inside the Arabic line.
          l10n.creditExceededDetails(
            _isolate(formatter.format(limit)),
            _isolate(formatter.format(over)),
          ),
        ].join('\n'),
      ),
      CreditCheckExceeded() => StatusBanner.notice(
        message: l10n.creditExceeded,
      ),
    };
  }
}

/// Unicode LEFT-TO-RIGHT ISOLATE ... POP DIRECTIONAL ISOLATE.
String _isolate(String text) => '\u2066$text\u2069';
