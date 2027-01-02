import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/sale_error_text.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_customer_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/print_choice_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Opened by "حفظ وطباعة": finalizes the server draft. The total is the
/// server's, in the payment currency; the seller picks "مدفوعة" or "دين"
/// (no partial payment: a later payment is "تسديد دين"), the currency and
/// method, for a debt an optional due date, and what prints. Choosing "دين"
/// on a walk-in sale opens the customer picker at once. Closes itself once
/// the server finalized the sale.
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
  static final _date = DateFormat('yyyy/MM/dd', 'en');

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

  bool _closed = false;

  /// Once: the sheet still listens while it slides out, and a second pop
  /// would close the sale screen under it.
  void _close() {
    if (_closed) return;
    _closed = true;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      // Saved, or the server no longer has the draft: the sale screen
      // shows what comes next.
      BlocListener<SaleCheckoutCubit, SaleCheckoutState>(
        listenWhen: (a, b) =>
            (a.saved == null && b.saved != null) ||
            (a.error != b.error && b.error?.code == ApiCodes.draftNotFound),
        listener: (_, _) => _close(),
      ),
      BlocListener<SaleDraftCubit, SaleDraftState>(
        listenWhen: (_, b) => b is SaleDraftExpired,
        listener: (_, _) => _close(),
      ),
    ],
    child: Builder(builder: _sheet),
  );

  Widget _sheet(BuildContext context) {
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
    final canSave = s.canSave(invoice) && !draftState.offline;

    return AppBottomSheet(
      title: l10n.paymentSheetTitle,
      actions: [
        // Pinned, so the seller sees it without scrolling.
        PrintChoiceWidget(
          selected: s.printChoice,
          onChanged: idle ? checkout.setPrintChoice : null,
        ),
        AppButton(
          label: switch (s.mode) {
            PaymentMode.full => l10n.confirmFullSale(s.printChoice.copies),
            PaymentMode.debt => l10n.confirmCreditSale(s.printChoice.copies),
          },
          icon: s.printChoice == PrintChoice.saveOnly
              ? Icons.check_rounded
              : Icons.print_outlined,
          expand: true,
          isLoading: s.saving,
          onPressed: canSave ? () => unawaited(checkout.save(invoice)) : null,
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
              onChanged: idle
                  ? (mode) {
                      checkout.setMode(mode);
                      if (mode == PaymentMode.debt &&
                          invoice.customer == null &&
                          draftState.canEdit) {
                        widget.onChooseCustomer();
                      }
                    }
                  : null,
              options: [
                SegmentOption(
                  value: PaymentMode.full,
                  label: l10n.paymentStatusPaid,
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
          PaymentCustomerRowWidget(
            customer: invoice.customer,
            missing: s.needsCustomer(invoice),
            onChoose: idle && draftState.canEdit
                ? widget.onChooseCustomer
                : null,
            onAdd: idle && draftState.canEdit ? widget.onAddCustomer : null,
          ),
          if (s.mode == PaymentMode.debt) ...[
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
