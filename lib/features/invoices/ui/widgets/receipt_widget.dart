import 'package:dental_warehouse/core/constants/design/receipt_branding.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_items_table_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_parts_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_totals_box_widget.dart';
import 'package:material_ui/material_ui.dart';

/// What an invoice prints, in [currency], laid out like the shop's paper
/// receipt. On screen and for the printer it sits on a `ReceiptPaperWidget`.
///
/// Every amount is the server's. It never prints the seller, the price name,
/// the exchange rate, the payment method or a cost (Saleh, 2026-12-25).
class ReceiptWidget extends StatelessWidget {
  const new({
    required this.invoice,
    required this.currency,
    this.branding = ReceiptBranding.shop,
    super.key,
  });

  final InvoiceModel invoice;
  final Currency currency;
  final ReceiptBranding branding;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final i = invoice;
    final total = i.totals.adjusted.inCurrency(currency);
    // Debts are kept in USD: the remaining debt always prints in dollars.
    final due = i.payment.due.inCurrency(Currency.usd);
    // A replaced invoice owes nothing: its balance moved to the new one.
    final owes = !due.isZero && i.status != InvoiceStatus.replaced;
    final isReturn =
        i.reissue.replaces != null &&
        i.reissue.reason == ReissueReason.returned;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptHeader(branding: branding),
        ReceiptInfo(
          title: isReturn ? l10n.receiptKindReturn : l10n.receiptKindSale,
          number: i.invoiceNumber,
          subtitle: switch (i.reissue) {
            InvoiceReissueModel(:final replacedBy?) => l10n.invoiceReplacedBy(
              replacedBy.invoiceNumber,
            ),
            InvoiceReissueModel(:final replaces?) => l10n.receiptReplaces(
              replaces.invoiceNumber,
            ),
            _ => null,
          },
          customer: i.customer?.name ?? l10n.receiptWalkIn,
          at: i.finalizedAt ?? i.createdAt,
          note: i.notes,
        ),
        ReceiptItemsTableWidget(items: i.items, currency: currency),
        ReceiptTotalsBoxWidget(
          inWords: total,
          rows: [
            (label: l10n.receiptSum, amount: total, strong: false),
            (label: l10n.receiptNet, amount: total, strong: true),
            if (owes) ...[
              (
                label: l10n.receiptPaid,
                amount: i.payment.paid.inCurrency(currency),
                strong: false,
              ),
              (label: l10n.receiptDebtLeft, amount: due, strong: false),
            ],
          ],
        ),
        ReceiptFooter(branding: branding, qrData: i.invoiceNumber),
      ],
    );
  }
}
