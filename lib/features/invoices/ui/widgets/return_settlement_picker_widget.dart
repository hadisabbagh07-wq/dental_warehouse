import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_state.dart';
import 'package:material_ui/material_ui.dart';

/// The settlement of the return: store credit or a refund (currency and
/// method), only when the return is more than the invoice's debt (the
/// server reduces the debt first); otherwise "يُخصم المرتجع كاملاً من
/// الدين". The app only sends the choice.
class ReturnSettlementPickerWidget extends StatelessWidget {
  const new({
    required this.state,
    required this.onSettlement,
    required this.onCurrency,
    required this.onMethod,
    super.key,
  });

  final SaleReturnReady state;

  /// Null while busy.
  final ValueChanged<ReturnSettlement>? onSettlement;
  final ValueChanged<MoneyCurrency>? onCurrency;
  final ValueChanged<PaymentMethod>? onMethod;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final hint = typo.label.copyWith(color: colors.muted);
    if (state.coveredByDebt) {
      return InfoCard(
        title: l10n.returnSettlementTitle,
        children: [
          Text(
            l10n.returnCoveredByDebt,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
        ],
      );
    }
    return InfoCard(
      title: l10n.returnSettlementTitle,
      children: [
        Text(l10n.returnSettlementHint, style: hint),
        const SizedBox(height: KSpacing.s12),
        if (state.storeCreditAllowed)
          SegmentedSwitch<ReturnSettlement>(
            selected: state.settlement,
            onChanged: onSettlement,
            options: [
              SegmentOption(
                value: ReturnSettlement.storeCredit,
                label: l10n.returnStoreCredit,
              ),
              SegmentOption(
                value: ReturnSettlement.refund,
                label: l10n.returnRefund,
              ),
            ],
          )
        else
          Text(l10n.returnWalkInRefund, style: hint),
        if (state.settlement == ReturnSettlement.refund) ...[
          const SizedBox(height: KSpacing.s16),
          Text(l10n.returnRefundCurrency, style: hint),
          const SizedBox(height: KSpacing.s8),
          CurrencyToggle(
            selected: state.refundCurrency.currency,
            onChanged: switch (onCurrency) {
              final f? => (c) => f(MoneyCurrency.of(c)),
              null => null,
            },
          ),
          const SizedBox(height: KSpacing.s16),
          Text(l10n.returnRefundMethod, style: hint),
          const SizedBox(height: KSpacing.s8),
          SegmentedSwitch<PaymentMethod>(
            selected: state.refundMethod,
            onChanged: onMethod,
            options: [
              SegmentOption(
                value: PaymentMethod.cash,
                label: l10n.paymentMethodCash,
              ),
              SegmentOption(
                value: PaymentMethod.bankTransfer,
                label: l10n.paymentMethodBank,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
