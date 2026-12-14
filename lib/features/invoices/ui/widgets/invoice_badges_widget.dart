import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// Arabic names of an invoice's payment state.
extension InvoiceStatusText on AppLocalizations {
  /// The server's `summary` for a status the app does not know.
  String? paymentStatus(InvoicePaymentInfoModel payment) =>
      switch (payment.status) {
        PaymentStatus.paid => paymentStatusPaid,
        PaymentStatus.partial => paymentStatusPartial,
        PaymentStatus.unpaid => paymentStatusUnpaid,
        PaymentStatus.unknown => payment.summary,
      };
}

/// The badges of an invoice: its status when it is not a plain final
/// invoice (the server's `status_label`: draft, cancelled, replaced), how
/// much is paid, and "متأخرة" past the due date.
class InvoiceBadgesWidget extends StatelessWidget {
  const new({required this.invoice, super.key});

  final InvoiceModel invoice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final payment = invoice.payment;
    final status = invoice.status == InvoiceStatus.finalized
        ? null
        : invoice.statusLabel;
    final paid = invoice.status == InvoiceStatus.finalized
        ? l10n.paymentStatus(payment)
        : null;
    return Wrap(
      spacing: KSpacing.s8,
      runSpacing: KSpacing.s4,
      children: [
        if (status != null)
          _Pill(
            text: status,
            background: invoice.status == InvoiceStatus.replaced
                ? colors.surfaceAlt
                : colors.dangerTint,
            foreground: invoice.status == InvoiceStatus.replaced
                ? colors.ink
                : colors.onDangerTint,
          ),
        if (paid != null)
          _Pill(
            text: paid,
            background: switch (payment.status) {
              PaymentStatus.paid => colors.successTint,
              PaymentStatus.partial => colors.primaryTint,
              _ => colors.warningTint,
            },
            foreground: switch (payment.status) {
              PaymentStatus.paid => colors.onSuccessTint,
              PaymentStatus.partial => colors.primaryStrong,
              _ => colors.onWarningTint,
            },
          ),
        if (paid != null && payment.isOverdue)
          _Pill(
            text: l10n.invoiceOverdue,
            background: colors.dangerTint,
            foreground: colors.onDangerTint,
          ),
      ],
    );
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
