import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The server's amounts in [currency]: total (with the other currency and
/// the invoice's rate), paid, returned, what the invoice still owes and
/// its due date. Nothing is computed here. A replaced invoice owes nothing
/// any more: instead of the remaining amount it links to [movedTo], the
/// invoice that now holds the balance.
class InvoiceAmountsCardWidget extends StatelessWidget {
  const new({
    required this.invoice,
    required this.currency,
    this.movedTo,
    this.onOpenMoved,
    super.key,
  });

  final InvoiceModel invoice;
  final Currency currency;
  final InvoiceRefModel? movedTo;
  final VoidCallback? onOpenMoved;

  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const formatter = MoneyFormatter();
    final total = invoice.totals.adjusted;
    final payment = invoice.payment;
    final returned = invoice.returns.returned.inCurrency(currency);
    return InfoCard(
      title: l10n.invoiceAmountsSection,
      children: [
        _AmountRow(
          label: l10n.saleTotal,
          value: total.inCurrency(currency),
          large: true,
        ),
        Text(
          l10n.saleEquivalentAndRate(
            formatter.formatValue(total.inCurrency(currency.other)),
            formatter.rateValue(invoice.exchangeRate),
          ),
          style: context.typo.label.copyWith(
            color: context.colors.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        _AmountRow(
          label: l10n.receiptPaid,
          value: payment.paid.inCurrency(currency),
        ),
        if (!returned.isZero)
          _AmountRow(label: l10n.invoiceReturnedAmount, value: returned),
        if (movedTo case final moved?)
          _MovedLink(
            label: l10n.invoiceBalanceMoved(moved.invoiceNumber),
            onTap: onOpenMoved,
          )
        else
          _AmountRow(
            label: l10n.invoiceRemaining,
            value: payment.due.inCurrency(currency),
          ),
        if (payment.dueDate case final due? when movedTo == null)
          InfoLine(
            label: l10n.invoiceDueDateLabel,
            value: _date.format(due.toLocal()),
            ltr: true,
          ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const new({required this.label, required this.value, this.large = false});

  final String label;
  final MoneyValue value;
  final bool large;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        Text(
          label,
          style: (large ? context.typo.bodyStrong : context.typo.body).copyWith(
            color: context.colors.ink,
          ),
        ),
        const SizedBox(width: KSpacing.s8),
        // A long amount at a large text scale shrinks rather than breaking
        // the label in the middle of a word.
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: PriceText.value(
              value,
              size: large ? PriceSize.large : PriceSize.medium,
              color: large ? null : context.colors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}

/// "انتقل الرصيد إلى الفاتورة …" as a link that wraps instead of being cut.
class _MovedLink extends StatelessWidget {
  const new({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: KRadii.thumbAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: KSpacing.minTouchTarget),
          child: Row(
            children: [
              Icon(
                Icons.swap_horiz_rounded,
                size: KSpacing.s20,
                color: colors.primary,
              ),
              const SizedBox(width: KSpacing.s8),
              Expanded(
                child: Text(
                  label,
                  style: context.typo.bodyStrong.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
