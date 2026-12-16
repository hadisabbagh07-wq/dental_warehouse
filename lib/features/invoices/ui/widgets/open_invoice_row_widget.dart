import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// One open invoice of a customer's account: number, date, what is left
/// (in [currency], the server's value) and "متأخرة" past its due date.
/// The row opens the invoice.
class OpenInvoiceRowWidget extends StatelessWidget {
  const new({
    required this.invoice,
    required this.currency,
    required this.onTap,
    super.key,
  });

  final OpenInvoiceModel invoice;
  final Currency currency;
  final VoidCallback onTap;

  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final i = invoice;
    final due = l10n.accountInvoiceDue(
      const MoneyFormatter().formatValueInText(i.due.inCurrency(currency)),
    );
    final status = switch (i.paymentStatus) {
      PaymentStatus.partial => l10n.paymentStatusPartial,
      PaymentStatus.paid => l10n.paymentStatusPaid,
      _ => l10n.paymentStatusUnpaid,
    };
    final when = i.finalizedAt == null
        ? null
        : _date.format(i.finalizedAt!.toLocal());
    return Semantics(
      button: true,
      label: [
        i.invoiceNumber,
        ?when,
        status,
        due,
        if (i.isOverdue) l10n.invoiceOverdue,
      ].join('، '),
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i.invoiceNumber,
                        textDirection: TextDirection.ltr,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                      const SizedBox(height: KSpacing.s4),
                      Text(
                        [?when, status].join('  ·  '),
                        style: typo.label.copyWith(color: colors.muted),
                      ),
                      const SizedBox(height: KSpacing.s4),
                      Text(
                        due,
                        style: typo.body.copyWith(
                          color: colors.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                if (i.isOverdue) ...[
                  const SizedBox(width: KSpacing.s8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerTint,
                      borderRadius: KRadii.pillAll,
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: KSpacing.s8,
                        vertical: KSpacing.s4,
                      ),
                      child: Text(
                        l10n.invoiceOverdue,
                        style: typo.caption.copyWith(
                          color: colors.onDangerTint,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: KSpacing.s8),
                Icon(Icons.chevron_right_rounded, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
