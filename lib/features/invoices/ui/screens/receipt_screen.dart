import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_missing_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_page_widget.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What opens the receipt: the final invoice, the currency its amounts
/// print in, how many copies print by themselves (0 after "حفظ فقط"), and
/// whether it is "إعادة الطباعة" from the invoice, which never opens the
/// cash drawer.
typedef SaleReceipt = ({
  InvoiceModel invoice,
  Currency currency,
  int copies,
  bool isReprint,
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
    return ReceiptPageWidget(
      title: l10n.receiptTitle,
      job: InvoicePrintJob(
        invoice: r.invoice,
        currency: r.currency,
        isReprint: r.isReprint,
      ),
      copies: r.copies,
      failedText: r.isReprint ? null : l10n.printFailedInvoiceSaved,
      onDone: done,
      onNewInvoice: r.isReprint
          ? null
          : () => context.pushReplacementNamed(Routes.newSaleName),
    );
  }
}
