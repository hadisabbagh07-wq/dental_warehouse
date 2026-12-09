import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// "ملخص الإرجاع": the value, then "يُخصم من دين الفاتورة X" and
/// "يُعاد نقداً للزبون Y", in the invoice currency, from
/// `ReturnCalculator`. A hint while nothing is picked.
class ReturnBreakdownWidget extends StatelessWidget {
  const new({required this.settled, super.key});

  final ReturnSettled? settled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final s = settled;
    return InfoCard(
      title: l10n.returnBreakdownTitle,
      children: s == null
          ? [
              Text(
                l10n.returnNothingPicked,
                style: context.typo.body.copyWith(color: colors.muted),
              ),
            ]
          : [
              _Row(label: l10n.returnAmount, amount: s.amount, strong: true),
              Text(
                '≈ ${const MoneyFormatter().format(s.equivalent)}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.end,
                style: context.typo.label.copyWith(color: colors.muted),
              ),
              _Row(label: l10n.returnDebtReduction, amount: s.debtReduction),
              _Row(label: l10n.returnCashRefund, amount: s.cashRefund),
            ],
    );
  }
}

class _Row extends StatelessWidget {
  const new({required this.label, required this.amount, this.strong = false});

  final String label;
  final Money amount;
  final bool strong;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: (strong ? context.typo.bodyStrong : context.typo.body)
                .copyWith(color: context.colors.ink),
          ),
        ),
        const SizedBox(width: KSpacing.s8),
        PriceText(amount, color: strong ? null : context.colors.ink),
      ],
    ),
  );
}
