import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The returns made against this invoice, each with its split: what came
/// off the invoice's debt and what was refunded in cash.
class InvoiceReturnsCardWidget extends StatelessWidget {
  const new({required this.returns, super.key});

  final List<SaleReturnModel> returns;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const formatter = MoneyFormatter();
    final muted = typo.label.copyWith(
      color: colors.muted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return InfoCard(
      title: l10n.invoiceReturnsSection(returns.length),
      children: [
        for (final (i, r) in returns.indexed) ...[
          if (i > 0) Divider(color: colors.border),
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      r.number,
                      textDirection: TextDirection.ltr,
                      style: typo.bodyStrong.copyWith(color: colors.ink),
                    ),
                    const SizedBox(width: KSpacing.s8),
                    Expanded(
                      child: Text(
                        l10n.returnItemsCount(
                          r.lines.fold(0, (sum, l) => sum + l.quantity),
                        ),
                        style: muted,
                      ),
                    ),
                    PriceText(r.amount, color: colors.ink),
                  ],
                ),
                const SizedBox(height: KSpacing.s4),
                Text(
                  _date.format(r.createdAt.toLocal()),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.end,
                  style: muted,
                ),
                const SizedBox(height: KSpacing.s4),
                Wrap(
                  spacing: KSpacing.s12,
                  children: [
                    if (r.debtReduction.isPositive)
                      Text(
                        l10n.returnDebtPart(formatter.format(r.debtReduction)),
                        style: muted,
                      ),
                    if (r.cashRefund.isPositive)
                      Text(
                        l10n.returnCashPart(formatter.format(r.cashRefund)),
                        style: muted,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
