import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_missing_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_page_widget.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Why a receipt opened.
enum ReceiptReason {
  /// "حفظ وطباعة": prints by itself.
  savedAndPrint,

  /// "حفظ فقط": prints when asked.
  savedOnly,

  /// "إعادة الطباعة" from the invoice: prints by itself, and never opens
  /// the cash drawer.
  reprint,
}

/// What opens the receipt: the final invoice, the currency its amounts
/// print in, and why.
typedef SaleReceipt = ({
  InvoiceModel invoice,
  Currency currency,
  ReceiptReason reason,
});

/// The receipt of an invoice, right after the sale or again later.
/// [receipt] comes with the navigation; a reopened link without it shows an
/// empty state.
class ReceiptScreen extends StatelessWidget {
  const new({required this.receipt, super.key});

  final SaleReceipt? receipt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    void done() =>
        context.canPop() ? context.pop() : context.goNamed(Routes.homeName);
    final r = receipt;
    if (r == null) {
      return ReceiptMissingWidget(title: l10n.receiptTitle, onDone: done);
    }
    final isReprint = r.reason == ReceiptReason.reprint;
    return ReceiptPageWidget(
      title: l10n.receiptTitle,
      job: InvoicePrintJob(
        invoice: r.invoice,
        currency: r.currency,
        isReprint: isReprint,
      ),
      printNow: r.reason != ReceiptReason.savedOnly,
      failedText: isReprint ? null : l10n.printFailedInvoiceSaved,
      onDone: done,
      onNewInvoice: isReprint
          ? null
          : () => context.pushReplacementNamed(Routes.newSaleName),
    );
  }
}
