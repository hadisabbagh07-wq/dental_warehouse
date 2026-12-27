import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_test_page_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_widget.dart';
import 'package:material_ui/material_ui.dart';

/// What a [PrintJob] looks like on paper.
class PrintJobReceiptWidget extends StatelessWidget {
  const new({required this.job, super.key});

  final PrintJob job;

  @override
  Widget build(BuildContext context) => switch (job) {
    InvoicePrintJob(:final invoice, :final currency) => ReceiptWidget(
      invoice: invoice,
      currency: currency,
    ),
    PaymentPrintJob(:final payment, :final invoice, :final customerName) =>
      PaymentReceiptWidget(
        payment: payment,
        invoice: invoice,
        customerName: customerName,
      ),
    TestPagePrintJob() => const ReceiptTestPageWidget(),
  };
}
