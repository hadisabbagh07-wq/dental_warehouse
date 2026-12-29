import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:material_ui/material_ui.dart';

/// A settled return as the server reports it (`GET /invoices/{id}/returns`):
/// what came back, then how it was settled (debt first, then store credit
/// or a refund in the chosen currency).
class ReturnSettledCardWidget extends StatelessWidget {
  const new({required this.returned, required this.currency, super.key});

  final ReturnModel returned;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const formatter = MoneyFormatter();
    final s = returned.settlement;
    final refund = s.refund;
    final debt = s.debtReduced.inCurrency(currency);
    final credit = s.storeCredit.inCurrency(currency);
    return InfoCard(
      title: l10n.returnSettledTitle(returned.returnNumber),
      children: [
        for (final line in returned.items)
          InfoLine(
            label: l10n.returnPendingLine(
              line.quantity,
              l10n.itemInUnit(line.productName, line.unitName),
            ),
            value: formatter.formatValue(line.lineTotal.inCurrency(currency)),
          ),
        InfoLine(
          label: l10n.returnAmount,
          value: formatter.formatValue(returned.total.inCurrency(currency)),
        ),
        if (!debt.isZero)
          InfoLine(
            label: l10n.returnDebtReduced,
            value: formatter.formatValue(debt),
          ),
        if (!credit.isZero)
          InfoLine(
            label: l10n.returnStoreCredit,
            value: formatter.formatValue(credit),
          ),
        if (refund.amount case final amount? when !amount.isZero)
          InfoLine(
            label: l10n.returnRefunded,
            value: l10n.returnRefundedValue(
              formatter.formatValue(amount),
              refund.method == PaymentMethod.bankTransfer
                  ? l10n.paymentMethodBank
                  : l10n.paymentMethodCash,
            ),
          ),
      ],
    );
  }
}
