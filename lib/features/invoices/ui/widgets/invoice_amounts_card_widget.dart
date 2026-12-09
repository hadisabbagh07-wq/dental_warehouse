import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:material_ui/material_ui.dart';

/// Total in the invoice currency and its equivalent at the invoice's own
/// rate, what was paid, what came back and what the invoice still owes
/// (shown to every role, D8).
class InvoiceAmountsCardWidget extends StatelessWidget {
  const new({required this.details, super.key});

  final InvoiceDetailsModel details;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final i = details.invoice;
    const formatter = MoneyFormatter();
    final other = i.currency == Currency.syp ? Currency.usd : Currency.syp;
    final returned = Money.sum(
      i.currency,
      details.returns.map((r) => r.amount),
    );
    return InfoCard(
      title: l10n.invoiceAmountsSection,
      children: [
        _AmountRow(label: l10n.saleTotal, amount: i.total, large: true),
        Text(
          l10n.saleEquivalentAndRate(
            formatter.format(i.rate.convert(i.total, other)),
            formatter.rate(i.rate),
          ),
          style: context.typo.label.copyWith(
            color: context.colors.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        _AmountRow(label: l10n.receiptPaid, amount: i.paid),
        if (details.returns.isNotEmpty)
          _AmountRow(label: l10n.invoiceReturnedAmount, amount: returned),
        _AmountRow(label: l10n.invoiceRemaining, amount: details.remainingDebt),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const new({required this.label, required this.amount, this.large = false});

  final String label;
  final Money amount;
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
            child: PriceText(
              amount,
              size: large ? PriceSize.large : PriceSize.medium,
              color: large ? null : context.colors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}
