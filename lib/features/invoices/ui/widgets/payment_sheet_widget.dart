import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_customer_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_error_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Opened by "حفظ وطباعة": finalizes the server draft. The total is the
/// server's, in the payment currency; the seller picks full, partial (with
/// the paid amount) or debt, the currency and method, and an optional due
/// date. Closes itself once the server finalized the sale.
class PaymentSheetWidget extends StatefulWidget {
  const new({
    required this.onChooseCustomer,
    required this.onAddCustomer,
    super.key,
  });

  final VoidCallback onChooseCustomer;
  final VoidCallback onAddCustomer;

  @override
  State<PaymentSheetWidget> createState() => _PaymentSheetWidgetState();
}

class _PaymentSheetWidgetState extends State<PaymentSheetWidget> {
  late final TextEditingController _paid;
  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  void initState() {
    super.initState();
    _paid = TextEditingController(
      text: context.read<SaleCheckoutCubit>().state.paidText,
    );
  }

  @override
  void dispose() {
    _paid.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate(DateTime? current) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: today,
      lastDate: DateTime(today.year + 2),
    );
    if (picked != null && mounted) {
      context.read<SaleCheckoutCubit>().setDueDate(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final checkout = context.read<SaleCheckoutCubit>();
    final s = context.watch<SaleCheckoutCubit>().state;
    final draftState = context.watch<SaleDraftCubit>().state;
    if (draftState is! SaleDraftReady) return const SizedBox.shrink();
    final invoice = draftState.invoice;
    final currency = s.currency.currency;
    const formatter = MoneyFormatter();
    const gap = SizedBox(height: KSpacing.s16);
    final idle = !s.saving;

    return BlocListener<SaleCheckoutCubit, SaleCheckoutState>(
      listenWhen: (a, b) => a.saved == null && b.saved != null,
      listener: (context, _) => Navigator.pop(context),
      child: AppBottomSheet(
        title: l10n.paymentSheetTitle,
        actions: [
          AppButton(
            label: switch (s.mode) {
              PaymentMode.full => l10n.confirmFullSale,
              PaymentMode.debt => l10n.confirmCreditSale,
              PaymentMode.partial => l10n.confirmPartialSale,
            },
            icon: Icons.print_outlined,
            expand: true,
            isLoading: s.saving,
            onPressed: s.canSave(invoice) && !draftState.offline
                ? () => unawaited(checkout.save(invoice))
                : null,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s.error case final error?) ...[
              StatusBanner(message: saleErrorText(l10n, error)),
              gap,
            ],
            _TotalRow(
              total: PriceText.value(
                invoice.totals.adjusted.inCurrency(currency),
                size: PriceSize.large,
              ),
              equivalent: l10n.saleEquivalentAndRate(
                formatter.formatValue(
                  invoice.totals.adjusted.inCurrency(currency.other),
                ),
                formatter.rateValue(invoice.exchangeRate),
              ),
            ),
            gap,
            _Labelled(
              label: l10n.paymentTypeLabel,
              child: SegmentedSwitch<PaymentMode>(
                selected: s.mode,
                onChanged: idle ? checkout.setMode : null,
                options: [
                  SegmentOption(
                    value: PaymentMode.full,
                    label: l10n.paymentFull,
                  ),
                  SegmentOption(
                    value: PaymentMode.partial,
                    label: l10n.paymentPartial,
                  ),
                  SegmentOption(
                    value: PaymentMode.debt,
                    label: l10n.paymentCredit,
                  ),
                ],
              ),
            ),
            gap,
            _Labelled(
              label: l10n.paymentCurrencyLabel,
              child: CurrencyToggle(
                selected: currency,
                onChanged: idle
                    ? (c) => checkout.setCurrency(MoneyCurrency.of(c))
                    : null,
              ),
            ),
            gap,
            _Labelled(
              label: l10n.paymentMethodLabel,
              child: SegmentedSwitch<PaymentMethod>(
                selected: s.method,
                onChanged: idle ? checkout.setMethod : null,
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
            ),
            gap,
            PaymentCustomerRowWidget(
              customer: invoice.customer,
              missing: s.needsCustomer(invoice),
              onChoose: idle && draftState.canEdit
                  ? widget.onChooseCustomer
                  : null,
              onAdd: idle && draftState.canEdit ? widget.onAddCustomer : null,
            ),
            if (s.mode == PaymentMode.partial) ...[
              gap,
              MoneyField(
                label: l10n.paidAmountLabel,
                currency: currency,
                controller: _paid,
                errorText: s.paidError == null
                    ? null
                    : l10n.fieldError(s.paidError!),
                onChanged: checkout.setPaidText,
              ),
            ],
            if (s.mode != PaymentMode.full) ...[
              gap,
              _DueDateRow(
                text: s.dueDate == null ? null : _date.format(s.dueDate!),
                onPick: idle ? () => unawaited(_pickDueDate(s.dueDate)) : null,
                onClear: idle && s.dueDate != null
                    ? () => checkout.setDueDate(null)
                    : null,
              ),
            ],
          ],
        ),
      ),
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

class _DueDateRow extends StatelessWidget {
  const new({required this.text, this.onPick, this.onClear});

  final String? text;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Labelled(
      label: l10n.dueDateLabel,
      child: Wrap(
        spacing: KSpacing.s8,
        runSpacing: KSpacing.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppButton(
            label: text ?? l10n.dueDatePick,
            icon: Icons.event_outlined,
            variant: AppButtonVariant.secondary,
            onPressed: onPick,
          ),
          if (text != null)
            AppButton(
              label: l10n.dueDateClear,
              variant: AppButtonVariant.ghost,
              onPressed: onClear,
            ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const new({required this.total, required this.equivalent});

  final Widget total;
  final String equivalent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.saleTotal,
          style: typo.label.copyWith(color: colors.muted),
        ),
        const SizedBox(height: KSpacing.s4),
        total,
        const SizedBox(height: KSpacing.s4),
        Text(equivalent, style: typo.label.copyWith(color: colors.muted)),
      ],
    );
  }
}
