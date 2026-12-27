import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_missing_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_page_widget.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What a debt payment hands to its receipt: the server's payment, the
/// invoice read again after it (null when that read failed), and who paid.
typedef DebtReceipt = ({
  PaymentModel payment,
  InvoiceModel? invoice,
  String? customerName,
});

/// The payment receipt, right after "تسديد دين"; it prints by itself. A
/// reopened link without the receipt shows an empty state.
class PaymentReceiptScreen extends StatelessWidget {
  const new({required this.receipt, super.key});

  final DebtReceipt? receipt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    void done() =>
        context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);
    final r = receipt;
    if (r == null) {
      return ReceiptMissingWidget(
        title: l10n.paymentReceiptTitle,
        onDone: done,
      );
    }
    return ReceiptPageWidget(
      title: l10n.paymentReceiptTitle,
      job: PaymentPrintJob(
        payment: r.payment,
        invoice: r.invoice,
        customerName: r.customerName,
      ),
      printNow: true,
      failedText: l10n.printFailedPaymentSaved,
      onDone: done,
    );
  }
}
