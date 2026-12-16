import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// An amount on the receipt, in equal-width digits.
class ReceiptMoney extends StatelessWidget {
  const new(this.amount, {this.strong = false, super.key});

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

/// One "label  value" row of the receipt; [money] shows an amount.
class ReceiptPair extends StatelessWidget {
  const new({
    required this.label,
    this.value,
    this.money,
    this.strong = false,
    super.key,
  });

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
              ReceiptMoney(m, strong: strong)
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
