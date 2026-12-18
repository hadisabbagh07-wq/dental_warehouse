import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/debt_payment/debt_payment_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The "تسديد دين" form: what is left (the server's pair), the payment
/// currency and method, and the amount ("كامل المتبقي" fills it).
class DebtPaymentFormWidget extends StatefulWidget {
  const new({
    required this.state,
    required this.formatAmount,
    this.serverAmountError,
    super.key,
  });

  final DebtPaymentReady state;

  /// The server's message for `amount` (for example more than is left).
  final String? serverAmountError;

  /// Groups a plain amount for the field (`1755000` → `1,755,000`).
  final String Function(String text) formatAmount;

  @override
  State<DebtPaymentFormWidget> createState() => _DebtPaymentFormWidgetState();
}

class _DebtPaymentFormWidgetState extends State<DebtPaymentFormWidget> {
  late final TextEditingController _amount;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: widget.state.amountText);
  }

  @override
  void didUpdateWidget(DebtPaymentFormWidget old) {
    super.didUpdateWidget(old);
    final s = widget.state;
    // "كامل المتبقي" (and a currency change after it) writes the field.
    if (s.full &&
        (!old.state.full ||
            old.state.currency != s.currency ||
            old.state.amountText != s.amountText)) {
      _amount.text = widget.formatAmount(s.amountText);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<DebtPaymentCubit>();
    final s = widget.state;
    final i = s.invoice;
    final currency = s.currency.currency;
    final idle = !s.saving;
    const gap = SizedBox(height: KSpacing.s16);
    final localError = s.amountError == null
        ? null
        : l10n.fieldError(s.amountError!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          i.customer?.name ?? l10n.walkInCustomer,
          style: typo.title.copyWith(color: colors.ink),
        ),
        const SizedBox(height: KSpacing.s4),
        Text(
          l10n.debtPayInvoice(i.invoiceNumber),
          style: typo.body.copyWith(color: colors.muted),
        ),
        const SizedBox(height: KSpacing.s12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: KRadii.cardAll,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.invoiceRemaining,
                  style: typo.label.copyWith(color: colors.muted),
                ),
                const SizedBox(height: KSpacing.s4),
                PriceText.value(s.remaining, size: PriceSize.large),
                const SizedBox(height: KSpacing.s4),
                Text(
                  l10n.debtEquivalent(
                    const MoneyFormatter().formatValueInText(
                      i.payment.due.inCurrency(currency.other),
                    ),
                  ),
                  style: typo.label.copyWith(color: colors.muted),
                ),
              ],
            ),
          ),
        ),
        gap,
        _Labelled(
          label: l10n.paymentCurrencyLabel,
          child: CurrencyToggle(
            selected: currency,
            onChanged: idle
                ? (c) => cubit.setCurrency(MoneyCurrency.of(c))
                : null,
          ),
        ),
        gap,
        _Labelled(
          label: l10n.paymentMethodLabel,
          child: SegmentedSwitch<PaymentMethod>(
            selected: s.method,
            onChanged: idle ? cubit.setMethod : null,
            options: [
              SegmentOption(
                value: PaymentMethod.cash,
                label: l10n.paymentMethodCash,
              ),
              SegmentOption(
                value: PaymentMethod.card,
                label: l10n.paymentMethodCard,
              ),
              SegmentOption(
                value: PaymentMethod.bankTransfer,
                label: l10n.paymentMethodBank,
              ),
            ],
          ),
        ),
        gap,
        MoneyField(
          label: l10n.paidAmountLabel,
          currency: currency,
          controller: _amount,
          errorText: widget.serverAmountError ?? localError,
          onChanged: idle ? cubit.setAmountText : null,
        ),
        const SizedBox(height: KSpacing.s8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            label: l10n.debtPayRemaining,
            icon: Icons.done_all_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: idle ? cubit.payRemaining : null,
          ),
        ),
        const SizedBox(height: KSpacing.s12),
        Text(l10n.debtPayHint, style: typo.label.copyWith(color: colors.muted)),
      ],
    );
  }
}

class _Labelled extends StatelessWidget {
  const new({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: context.typo.label),
      const SizedBox(height: KSpacing.s8),
      child,
    ],
  );
}
