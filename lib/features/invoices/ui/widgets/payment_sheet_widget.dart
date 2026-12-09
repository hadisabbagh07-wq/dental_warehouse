import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/credit_warning_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_customer_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_save_error_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Opened by "حفظ وطباعة": how the sale is paid, who carries the debt,
/// the credit warning and the save. Closes itself once the sale is saved.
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
  bool _refreshing = false;
  bool _refreshFailed = false;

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

  Future<void> _refreshRate() async {
    setState(() {
      _refreshing = true;
      _refreshFailed = false;
    });
    final ok = await context.read<SaleDraftCubit>().refreshRate();
    if (!mounted) return;
    setState(() {
      _refreshing = false;
      _refreshFailed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final checkout = context.read<SaleCheckoutCubit>();
    final s = context.watch<SaleCheckoutCubit>().state;
    final draftState = context.watch<SaleDraftCubit>().state;
    if (draftState is! SaleDraftReady) return const SizedBox.shrink();
    final draft = draftState.draft;
    final totals = draftState.totals;
    const formatter = MoneyFormatter();
    const gap = SizedBox(height: KSpacing.s16);
    final issues = switch (s.settlement) {
      PaymentRejected(:final issues) => issues,
      _ => const <PaymentIssue>{},
    };
    final paidError = switch (s.paidError) {
      final code? => l10n.fieldError(code),
      null when s.paidText.trim().isEmpty => null,
      null when issues.contains(PaymentIssue.paidNotPositive) =>
        l10n.paidMustBePositive,
      null when issues.contains(PaymentIssue.paidNotBelowTotal) =>
        l10n.paidMustBeBelowTotal,
      null => null,
    };

    return BlocListener<SaleCheckoutCubit, SaleCheckoutState>(
      listenWhen: (a, b) => a.saved == null && b.saved != null,
      listener: (context, _) => Navigator.pop(context),
      child: AppBottomSheet(
        title: l10n.paymentSheetTitle,
        actions: [
          AppButton(
            label: switch (s.type) {
              PaymentType.cash => l10n.confirmCashSale,
              PaymentType.credit => l10n.confirmCreditSale,
              PaymentType.partial => l10n.confirmPartialSale,
            },
            icon: Icons.print_outlined,
            expand: true,
            isLoading: s.saving,
            onPressed: s.canSave ? () => unawaited(checkout.save()) : null,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s.error case final error?) ...[
              SaleSaveErrorWidget(
                error: error,
                rejection: s.rejection,
                lineNames: [for (final l in draft.lines) l.name],
                onRetry: () => unawaited(checkout.save()),
                onRefreshRate: () => unawaited(_refreshRate()),
                refreshingRate: _refreshing,
                refreshFailed: _refreshFailed,
              ),
              gap,
            ],
            _TotalRow(
              total: PriceText(totals.total, size: PriceSize.large),
              equivalent: l10n.saleEquivalentAndRate(
                formatter.format(totals.equivalent),
                formatter.rate(draft.rate),
              ),
            ),
            gap,
            Text(l10n.paymentTypeLabel, style: context.typo.label),
            const SizedBox(height: KSpacing.s8),
            SegmentedSwitch<PaymentType>(
              selected: s.type,
              onChanged: s.saving
                  ? null
                  : (t) => unawaited(checkout.setType(t)),
              options: [
                SegmentOption(value: PaymentType.cash, label: l10n.paymentCash),
                SegmentOption(
                  value: PaymentType.credit,
                  label: l10n.paymentCredit,
                ),
                SegmentOption(
                  value: PaymentType.partial,
                  label: l10n.paymentPartial,
                ),
              ],
            ),
            gap,
            PaymentCustomerRowWidget(
              customer: draft.customer,
              missing: issues.contains(PaymentIssue.customerRequired),
              onChoose: s.saving ? null : widget.onChooseCustomer,
              onAdd: s.saving ? null : widget.onAddCustomer,
            ),
            if (s.type == PaymentType.partial) ...[
              gap,
              MoneyField(
                label: l10n.paidAmountLabel,
                currency: draft.currency,
                controller: _paid,
                errorText: paidError,
                onChanged: (t) => unawaited(checkout.setPaidText(t)),
              ),
            ],
            if (s.settlement case PaymentSettled(:final paid, :final debtAdded)
                when debtAdded.isPositive) ...[
              gap,
              _AmountRow(label: l10n.paidNowLabel, amount: PriceText(paid)),
              const SizedBox(height: KSpacing.s8),
              _AmountRow(
                label: l10n.debtAddedLabel,
                amount: PriceText(debtAdded, color: context.colors.ink),
              ),
            ],
            if (s.credit is! CreditCheckNone && s.credit is! CreditCheckOk) ...[
              gap,
              CreditWarningWidget(check: s.credit),
            ],
          ],
        ),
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

class _AmountRow extends StatelessWidget {
  const new({required this.label, required this.amount});

  final String label;
  final Widget amount;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: context.typo.body.copyWith(color: context.colors.ink),
          ),
        ),
        amount,
      ],
    ),
  );
}
