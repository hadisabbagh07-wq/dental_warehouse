import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The payment status form: "مدفوعة" (the server's due amount, payment
/// currency, method, optional note) or "دين" (the server's paid amount,
/// optional reason).
class PaymentStatusFormWidget extends StatelessWidget {
  const new({required this.state, super.key});

  final PaymentStatusReady state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PaymentStatusCubit>();
    final s = state;
    final i = s.invoice;
    final idle = !s.saving;
    final paid = s.change == PaymentStatusChange.paid;
    const gap = SizedBox(height: KSpacing.s16);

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
        gap,
        SegmentedSwitch<PaymentStatusChange>(
          selected: s.change,
          onChanged: idle ? cubit.choose : null,
          options: [
            SegmentOption(
              value: PaymentStatusChange.paid,
              label: l10n.paymentStatusPaid,
            ),
            SegmentOption(
              value: PaymentStatusChange.unpaid,
              label: l10n.paymentCredit,
            ),
          ],
        ),
        gap,
        if (paid && !s.canPay)
          _Note(text: l10n.paymentStatusAlreadyPaid)
        else if (!paid && !s.canUnpay)
          _Note(text: l10n.paymentStatusNothingPaid)
        else ...[
          _Amount(
            label: paid
                ? l10n.paymentStatusDueLabel
                : l10n.paymentStatusPaidLabel,
            value: paid ? s.due : s.paid,
            other: (paid ? i.payment.due : i.payment.paid).inCurrency(
              s.currency.currency.other,
            ),
          ),
          gap,
          _Labelled(
            label: l10n.paymentCurrencyLabel,
            child: CurrencyToggle(
              selected: s.currency.currency,
              onChanged: idle
                  ? (c) => cubit.setCurrency(MoneyCurrency.of(c))
                  : null,
            ),
          ),
          gap,
          if (paid) ...[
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
            AppTextField(
              key: const ValueKey('payment-status-note'),
              label: l10n.paymentStatusNoteLabel,
              enabled: idle,
              maxLines: 2,
              onChanged: cubit.setNote,
            ),
          ] else ...[
            AppTextField(
              key: const ValueKey('payment-status-reason'),
              label: l10n.paymentStatusReasonLabel,
              enabled: idle,
              maxLines: 2,
              onChanged: cubit.setReason,
            ),
            const SizedBox(height: KSpacing.s12),
            Text(
              l10n.paymentStatusUnpaidHint,
              style: typo.label.copyWith(color: colors.muted),
            ),
          ],
        ],
      ],
    );
  }
}

class _Amount extends StatelessWidget {
  const new({required this.label, required this.value, required this.other});

  final String label;
  final MoneyValue value;
  final MoneyValue other;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: KRadii.cardAll,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: typo.label.copyWith(color: colors.muted)),
            const SizedBox(height: KSpacing.s4),
            PriceText.value(value, size: PriceSize.large),
            const SizedBox(height: KSpacing.s4),
            Text(
              context.l10n.debtEquivalent(
                const MoneyFormatter().formatValueInText(other),
              ),
              style: typo.label.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surfaceAlt,
      borderRadius: KRadii.cardAll,
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      child: Text(
        text,
        style: context.typo.body.copyWith(color: context.colors.muted),
      ),
    ),
  );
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
