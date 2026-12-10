import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "أثر التصحيح": paid and the invoice's debt before and after. The
/// "after" lines show only while the new payment is valid.
class CorrectionEffectWidget extends StatelessWidget {
  const new({required this.before, required this.after, super.key});

  final PaymentSettled before;
  final PaymentResult after;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return InfoCard(
      title: l10n.correctionDebtTitle,
      children: [
        _Row(label: l10n.correctionPaidBefore, amount: before.paid),
        _Row(label: l10n.correctionDebtBefore, amount: before.debtAdded),
        if (after case PaymentSettled(:final paid, :final debtAdded)) ...[
          Divider(color: context.colors.border),
          _Row(label: l10n.correctionPaidAfter, amount: paid, strong: true),
          _Row(
            label: l10n.correctionDebtAfter,
            amount: debtAdded,
            strong: true,
          ),
        ],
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
