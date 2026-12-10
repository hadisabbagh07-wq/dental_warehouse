import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Arabic names of payment types and return statuses.
extension InvoiceStatusText on AppLocalizations {
  String paymentType(PaymentType type) => switch (type) {
    PaymentType.cash => paymentCash,
    PaymentType.credit => paymentCredit,
    PaymentType.partial => paymentPartial,
  };

  /// Null for [ReturnStatus.none]: nothing to say.
  String? returnStatus(ReturnStatus status) => switch (status) {
    ReturnStatus.none => null,
    ReturnStatus.partial => returnStatusPartial,
    ReturnStatus.full => returnStatusFull,
  };
}

/// Pill with how the invoice was paid: cash green, credit amber,
/// partial blue.
class PaymentTypeBadgeWidget extends StatelessWidget {
  const new({required this.type, super.key});

  final PaymentType type;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = switch (type) {
      PaymentType.cash => (colors.successTint, colors.onSuccessTint),
      PaymentType.credit => (colors.warningTint, colors.onWarningTint),
      PaymentType.partial => (colors.primaryTint, colors.primaryStrong),
    };
    return _Pill(
      text: context.l10n.paymentType(type),
      background: background,
      foreground: foreground,
    );
  }
}

/// "مرتجعة" (red) or "مرتجعة جزئياً" (grey); nothing when no return.
class ReturnStatusBadgeWidget extends StatelessWidget {
  const new({required this.status, super.key});

  final ReturnStatus status;

  @override
  Widget build(BuildContext context) {
    final text = context.l10n.returnStatus(status);
    if (text == null) return const SizedBox.shrink();
    final colors = context.colors;
    final (background, foreground) = status == ReturnStatus.full
        ? (colors.dangerTint, colors.onDangerTint)
        : (colors.surfaceAlt, colors.ink);
    return _Pill(text: text, background: background, foreground: foreground);
  }
}

class _Pill extends StatelessWidget {
  const new({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: background, borderRadius: KRadii.pillAll),
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: KSpacing.s8,
        vertical: KSpacing.s4,
      ),
      child: Text(
        text,
        maxLines: 1,
        style: context.typo.caption.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}
