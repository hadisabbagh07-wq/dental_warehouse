import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_method_switch_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The "حالة الدفع" form: the invoice and its current status, the change
/// ("مدفوعة" / "دين", only those the invoice allows), and the exact server
/// amount it records or voids. "مدفوعة" asks for a currency, a method and
/// an optional note; "دين" for an optional reason. An invoice without a
/// customer shows "دين" disabled with the reason, and nothing to fill in
/// when no other change is left.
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
    final changes = i.paymentStatusChanges;
    final noCustomer = i.debtNeedsCustomer;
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
        const SizedBox(height: KSpacing.s8),
        InvoiceBadgesWidget(invoice: i),
        if (changes.length > 1 || noCustomer) ...[
          gap,
          _Labelled(
            label: l10n.paymentStatusChangeLabel,
            child: SegmentedSwitch<PaymentStatusChange>(
              selected: s.change,
              onChanged: idle ? cubit.setChange : null,
              options: [
                SegmentOption(
                  value: PaymentStatusChange.paid,
                  label: l10n.paymentStatusPaid,
                  enabled: i.canMarkPaid,
                ),
                SegmentOption(
                  value: PaymentStatusChange.unpaid,
                  label: l10n.paymentCredit,
                  enabled: i.canMarkUnpaid,
                ),
              ],
            ),
          ),
          if (noCustomer) ...[
            const SizedBox(height: KSpacing.s8),
            Text(
              l10n.paymentStatusDebtNeedsCustomer,
              key: const ValueKey('payment-status-needs-customer'),
              style: typo.label.copyWith(color: colors.muted),
            ),
          ],
        ],
        if (changes.contains(s.change)) ..._details(context),
      ],
    );
  }

  /// The chosen change: currency, the exact server amount, then its fields.
  List<Widget> _details(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PaymentStatusCubit>();
    final s = state;
    final i = s.invoice;
    final idle = !s.saving;
    final paid = s.change == PaymentStatusChange.paid;
    final currency = s.currency.currency;
    const gap = SizedBox(height: KSpacing.s16);
    return [
      // "دين" pays nothing: its amount shows in the display currency.
      if (paid) ...[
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
      ],
      gap,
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
                paid ? l10n.paymentStatusDueLabel : l10n.paymentStatusPaidLabel,
                style: typo.label.copyWith(color: colors.muted),
              ),
              const SizedBox(height: KSpacing.s4),
              PriceText.value(
                paid ? s.dueAmount : s.paidAmount,
                size: PriceSize.large,
              ),
              const SizedBox(height: KSpacing.s4),
              Text(
                l10n.debtEquivalent(
                  const MoneyFormatter().formatValueInText(
                    (paid ? i.payment.due : i.payment.paid).inCurrency(
                      currency.other,
                    ),
                  ),
                ),
                style: typo.label.copyWith(color: colors.muted),
              ),
            ],
          ),
        ),
      ),
      gap,
      if (paid) ...[
        _Labelled(
          label: l10n.paymentMethodLabel,
          child: PaymentMethodSwitchWidget(
            selected: s.method,
            onChanged: idle ? cubit.setMethod : null,
          ),
        ),
        gap,
        AppTextField(
          key: const ValueKey('payment-status-note'),
          label: l10n.paymentStatusNoteLabel,
          enabled: idle,
          onChanged: cubit.setNote,
        ),
      ] else
        AppTextField(
          key: const ValueKey('payment-status-reason'),
          label: l10n.paymentStatusReasonLabel,
          enabled: idle,
          maxLines: 3,
          onChanged: cubit.setReason,
        ),
      const SizedBox(height: KSpacing.s12),
      Text(
        paid ? l10n.paymentStatusPaidHint : l10n.paymentStatusUnpaidHint,
        style: typo.label.copyWith(color: colors.muted),
      ),
    ];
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
