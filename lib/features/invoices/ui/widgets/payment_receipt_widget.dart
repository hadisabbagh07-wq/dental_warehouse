import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_parts_widget.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The printed receipt of one debt payment, 80 mm wide: what was paid, in
/// the currency it was paid in, and what is left on the invoice (USD, as
/// debts are kept). Every amount is the server's.
class PaymentReceiptWidget extends StatelessWidget {
  const new({required this.payment, required this.invoice, super.key});

  final PaymentModel payment;

  /// The invoice read again after the payment; null when that failed.
  final InvoiceModel? invoice;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const formatter = MoneyFormatter();
    final p = payment;
    final i = invoice;
    final paidIn = p.currency.currency;
    final small = typo.label.copyWith(color: colors.muted);
    final invoiceNumber =
        i?.invoiceNumber ?? p.allocations.firstOrNull?.invoiceNumber;
    const divider = Padding(
      padding: EdgeInsetsDirectional.symmetric(vertical: KSpacing.s8),
      child: Divider(height: 1),
    );

    return Container(
      width: KSpacing.receiptWidth,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.appTitle,
            textAlign: TextAlign.center,
            style: typo.title.copyWith(color: colors.ink),
          ),
          const SizedBox(height: KSpacing.s4),
          Text(
            l10n.paymentReceiptTitle,
            textAlign: TextAlign.center,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
          Text(
            l10n.paymentReceiptNumber(p.id),
            textAlign: TextAlign.center,
            style: small,
          ),
          if (p.paidAt case final at?)
            Text(
              _date.format(at.toLocal()),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: small,
            ),
          divider,
          if (invoiceNumber != null)
            ReceiptPair(
              label: l10n.paymentReceiptInvoice,
              value: invoiceNumber,
            ),
          if (i != null)
            ReceiptPair(
              label: l10n.saleCustomerLabel,
              value: i.customer?.name ?? l10n.walkInCustomer,
            ),
          ReceiptPair(
            label: l10n.paymentMethodLabel,
            value: switch (p.method) {
              PaymentMethod.bankTransfer => l10n.paymentMethodBank,
              _ => l10n.paymentMethodCash,
            },
          ),
          divider,
          ReceiptPair(label: l10n.receiptPaid, money: p.amount, strong: true),
          ReceiptPair(
            label: l10n.receiptEquivalent,
            money: p.value.inCurrency(paidIn.other),
          ),
          ReceiptPair(
            label: l10n.receiptRate,
            value: formatter.rateValue(p.exchangeRate),
          ),
          divider,
          switch (i?.payment.due.inCurrency(Currency.usd)) {
            null => Text(
              l10n.paymentReceiptRemainingMissing,
              textAlign: TextAlign.center,
              style: small,
            ),
            final due when due.isZero => Text(
              l10n.paymentReceiptPaidOff,
              textAlign: TextAlign.center,
              style: typo.bodyStrong.copyWith(color: colors.ink),
            ),
            final due => ReceiptPair(
              label: l10n.receiptRemaining,
              money: due,
              strong: true,
            ),
          },
          divider,
          Text(l10n.receiptThanks, textAlign: TextAlign.center, style: small),
        ],
      ),
    );
  }
}
