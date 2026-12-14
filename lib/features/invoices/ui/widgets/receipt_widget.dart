import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The printed receipt, 80 mm wide ([KSpacing.receiptWidth]), in
/// [currency]. It is rendered to a bitmap for the thermal printer later,
/// so it shows only what the server sent on [invoice]: never a cost price,
/// and no amount the app computed.
class ReceiptWidget extends StatelessWidget {
  const new({required this.invoice, required this.currency, super.key});

  final InvoiceModel invoice;
  final Currency currency;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const formatter = MoneyFormatter();
    final i = invoice;
    final total = i.totals.adjusted.inCurrency(currency);
    final listTotal = i.totals.real.inCurrency(currency);
    // Debts are kept in USD: the remaining debt always prints in dollars.
    final due = i.payment.due.inCurrency(Currency.usd);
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
            l10n.receiptNumber(i.invoiceNumber),
            textAlign: TextAlign.center,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
          if (i.finalizedAt ?? i.createdAt case final at?)
            Text(
              _date.format(at.toLocal()),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: small,
            ),
          divider,
          _Pair(
            label: l10n.saleCustomerLabel,
            value: i.customer?.name ?? l10n.walkInCustomer,
          ),
          if (i.seller case final seller?)
            _Pair(label: l10n.receiptSeller, value: seller.name),
          _Pair(
            label: l10n.paymentTypeLabel,
            value: switch (i.payment.status) {
              PaymentStatus.paid => l10n.paymentFull,
              PaymentStatus.partial => l10n.paymentPartial,
              PaymentStatus.unpaid => l10n.paymentCredit,
              PaymentStatus.unknown => i.payment.summary ?? '',
            },
          ),
          _Pair(
            label: l10n.salePriceTierLabel,
            value: i.priceTierLabel ?? l10n.tierShort(i.priceTier),
          ),
          divider,
          for (final item in i.items) ..._line(context, item, currency),
          divider,
          if (total.isLessThan(listTotal))
            _Pair(label: l10n.receiptTotalBeforeDiscount, money: listTotal),
          _Pair(label: l10n.saleTotal, money: total, strong: true),
          _Pair(
            label: l10n.receiptEquivalent,
            money: i.totals.adjusted.inCurrency(currency.other),
          ),
          _Pair(
            label: l10n.receiptRate,
            value: formatter.rateValue(i.exchangeRate),
          ),
          _Pair(
            label: l10n.receiptPaid,
            money: i.payment.paid.inCurrency(currency),
          ),
          if (!due.isZero) _Pair(label: l10n.receiptRemaining, money: due),
          divider,
          Text(l10n.receiptThanks, textAlign: TextAlign.center, style: small),
        ],
      ),
    );
  }
}

/// One line as the customer sees it (Saleh, Phase 4a review): the price
/// sold at, and for a lowered price the list total before the discount.
/// Never "معدّل". The server sends both totals; the app subtracts nothing.
List<Widget> _line(
  BuildContext context,
  InvoiceItemModel item,
  Currency currency,
) {
  final l10n = context.l10n;
  final colors = context.colors;
  final typo = context.typo;
  const formatter = MoneyFormatter();
  final small = typo.label.copyWith(color: colors.muted);
  final unit = item.adjustedUnitPrice.inCurrency(currency);
  final lowered = unit.isLessThan(item.realUnitPrice.inCurrency(currency));
  return [
    Text(item.productName, style: typo.body.copyWith(color: colors.ink)),
    Row(
      children: [
        Expanded(
          child: Text(
            l10n.receiptLineDetail(item.quantity, formatter.formatValue(unit)),
            style: small,
          ),
        ),
        _Money(item.adjustedLineTotal.inCurrency(currency)),
      ],
    ),
    if (lowered)
      Text(
        l10n.receiptBeforeDiscount(
          formatter.formatValue(item.realLineTotal.inCurrency(currency)),
        ),
        style: small,
      ),
    const SizedBox(height: KSpacing.s8),
  ];
}

class _Money extends StatelessWidget {
  const new(this.amount, {this.strong = false});

  final MoneyValue amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    return Text(
      const MoneyFormatter().formatValue(amount),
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
  final MoneyValue? money;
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
