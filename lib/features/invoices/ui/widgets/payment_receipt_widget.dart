import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/constants/design/receipt_branding.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_parts_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_totals_box_widget.dart';
import 'package:material_ui/material_ui.dart';

/// The printed receipt of one debt payment: the customer, what was paid, in
/// the currency it was paid in, and what is left on the invoice (USD, as
/// debts are kept). Every amount is the server's; the payment method is
/// never printed.
class PaymentReceiptWidget extends StatelessWidget {
  const new({
    required this.payment,
    required this.invoice,
    this.customerName,
    this.branding = ReceiptBranding.shop,
    super.key,
  });

  final PaymentModel payment;

  /// The invoice read again after the payment; null when that failed.
  final InvoiceModel? invoice;

  /// Who paid, when [invoice] is missing.
  final String? customerName;
  final ReceiptBranding branding;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final i = invoice;
    final number =
        i?.invoiceNumber ?? payment.allocations.firstOrNull?.invoiceNumber;
    final due = i?.payment.due.inCurrency(Currency.usd);
    final message = switch (due) {
      null => l10n.paymentReceiptRemainingMissing,
      final due when due.isZero => l10n.paymentReceiptPaidOff,
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptHeader(branding: branding),
        ReceiptInfo(
          title: l10n.receiptKindPayment,
          number: number,
          customer: i == null
              ? customerName
              : i.customer?.name ?? l10n.receiptWalkIn,
          at: payment.paidAt,
        ),
        ReceiptTotalsBoxWidget(
          inWords: payment.amount,
          rows: [
            (label: l10n.receiptPaid, amount: payment.amount, strong: true),
            if (due != null)
              (label: l10n.receiptDebtLeft, amount: due, strong: false),
          ],
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: KSpacing.s8),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: context.typo.bodyStrong,
            ),
          ),
        ReceiptFooter(branding: branding, qrData: number),
      ],
    );
  }
}
