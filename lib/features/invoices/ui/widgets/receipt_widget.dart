import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The printed receipt, 80 mm wide ([KSpacing.receiptWidth]). Phase 6
/// renders this widget to a bitmap for the thermal printer, so it shows
/// only what is on [invoice]: never a cost price.
class ReceiptWidget extends StatelessWidget {
  const new({required this.invoice, super.key});

  final SaleInvoiceModel invoice;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const formatter = MoneyFormatter();
    final i = invoice;
    final other = i.currency == Currency.syp ? Currency.usd : Currency.syp;
    final small = typo.label.copyWith(color: colors.muted);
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
            l10n.receiptNumber(i.number),
            textAlign: TextAlign.center,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
          Text(
            _date.format(i.createdAt.toLocal()),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: small,
          ),
          divider,
          _Pair(
            label: l10n.saleCustomerLabel,
            value: i.customer?.name ?? l10n.walkInCustomer,
          ),
          if (i.createdByName case final seller?)
            _Pair(label: l10n.receiptSeller, value: seller),
          _Pair(
            label: l10n.paymentTypeLabel,
            value: switch (i.paymentType) {
              PaymentType.cash => l10n.paymentCash,
              PaymentType.credit => l10n.paymentCredit,
              PaymentType.partial => l10n.paymentPartial,
            },
          ),
          _Pair(
            label: l10n.salePriceTierLabel,
            value: switch (i.tier) {
              PriceTier.student => l10n.studentPriceShort,
              _ => l10n.retailPriceShort,
            },
          ),
          divider,
          for (final line in i.lines) ..._line(context, line),
          divider,
          _Pair(label: l10n.saleTotal, money: i.total, strong: true),
          _Pair(
            label: l10n.receiptEquivalent,
            money: i.rate.convert(i.total, other),
          ),
          _Pair(label: l10n.receiptRate, value: formatter.rate(i.rate)),
          _Pair(label: l10n.receiptPaid, money: i.paid),
          if (i.debtAdded.isPositive)
            _Pair(label: l10n.receiptRemaining, money: i.debtAdded),
          divider,
          Text(l10n.receiptThanks, textAlign: TextAlign.center, style: small),
        ],
      ),
    );
  }
}

/// One line as the customer sees it (Saleh, Phase 4a review): a price
/// lowered in the invoice is the base price and a discount under it; a
/// raised price is just the price. Never "معدّل" or the original price.
List<Widget> _line(BuildContext context, SaleInvoiceLineModel line) {
  final l10n = context.l10n;
  final colors = context.colors;
  final typo = context.typo;
  const formatter = MoneyFormatter();
  final small = typo.label.copyWith(color: colors.muted);
  final discounted = line.unitPrice < line.basePrice;
  final shownPrice = discounted ? line.basePrice : line.unitPrice;
  final gross = Money(
    shownPrice.minorUnits * line.quantity,
    shownPrice.currency,
  );
  Widget row(String left, Money right) => Row(
    children: [
      Expanded(child: Text(left, style: small)),
      _Money(right),
    ],
  );
  return [
    Text(line.name, style: typo.body.copyWith(color: colors.ink)),
    row(
      l10n.receiptLineDetail(line.quantity, formatter.format(shownPrice)),
      gross,
    ),
    if (discounted)
      row(
        l10n.receiptDiscount(formatter.format(gross - line.total)),
        line.total - gross,
      ),
    const SizedBox(height: KSpacing.s8),
  ];
}

class _Money extends StatelessWidget {
  const new(this.amount, {this.strong = false});

  final Money amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    // A discount is negative: in right-to-left text the minus reads
    // first, as Arabic receipts print it.
    return Text(
      const MoneyFormatter().format(amount),
      // As PriceText: "$" before the number; SYP follows the RTL text.
      textDirection: amount.currency == Currency.usd ? TextDirection.ltr : null,
      style: (strong ? typo.bodyStrong : typo.body).copyWith(
        color: context.colors.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const new({required this.label, this.value, this.money, this.strong = false});

  final String label;
  final String? value;
  final Money? money;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final style = (strong ? typo.bodyStrong : typo.body).copyWith(
      color: colors.ink,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s4),
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: style)),
            if (money case final m?)
              _Money(m, strong: strong)
            else
              Flexible(
                child: Text(
                  value ?? '',
                  textAlign: TextAlign.end,
                  style: style,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
