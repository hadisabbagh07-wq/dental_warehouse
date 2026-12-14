import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// One invoice in the list: customer, total in [currency], number,
/// date and badges; the seller too for an admin ([showSeller]). The row
/// opens the details.
class InvoiceRowWidget extends StatelessWidget {
  const new({
    required this.invoice,
    required this.currency,
    required this.onTap,
    this.showSeller = false,
    super.key,
  });

  final InvoiceModel invoice;
  final Currency currency;
  final VoidCallback onTap;
  final bool showSeller;

  static final _dateTime = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final customer = invoice.customer?.name ?? l10n.walkInCustomer;
    final at = invoice.finalizedAt ?? invoice.createdAt;
    final when = at == null ? '' : _dateTime.format(at.toLocal());
    final total = invoice.totals.adjusted.inCurrency(currency);
    final seller = showSeller ? invoice.seller?.name : null;
    return Semantics(
      button: true,
      label: [
        invoice.invoiceNumber,
        customer,
        when,
        const MoneyFormatter().formatValue(total),
        if (invoice.status != InvoiceStatus.finalized) ?invoice.statusLabel,
        if (invoice.status == InvoiceStatus.finalized)
          ?l10n.paymentStatus(invoice.payment),
        ?seller,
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        customer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(width: KSpacing.s8),
                    PriceText.value(total),
                  ],
                ),
                const SizedBox(height: KSpacing.s4),
                Row(
                  children: [
                    Text(
                      invoice.invoiceNumber,
                      textDirection: TextDirection.ltr,
                      style: typo.label.copyWith(
                        color: colors.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: KSpacing.s8),
                    Expanded(
                      child: Text(
                        when,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        style: typo.label.copyWith(
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                if (seller != null) ...[
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    '${l10n.receiptSeller}: $seller',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                ],
                const SizedBox(height: KSpacing.s8),
                InvoiceBadgesWidget(invoice: invoice),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder rows with the shape of [InvoiceRowWidget], announced once
/// as loading.
class InvoiceRowsSkeletonWidget extends StatelessWidget {
  const new({this.count = 5, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: context.l10n.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(height: KSpacing.s8),
              Container(
                padding: const EdgeInsetsDirectional.all(KSpacing.s12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: KRadii.cardAll,
                  border: Border.all(color: colors.border),
                ),
                child: const Column(
                  children: [
                    SkeletonLine(widthFactor: 0.7),
                    SizedBox(height: KSpacing.s12),
                    SkeletonLine(widthFactor: 0.4),
                    SizedBox(height: KSpacing.s12),
                    SkeletonLine(widthFactor: 0.25),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
