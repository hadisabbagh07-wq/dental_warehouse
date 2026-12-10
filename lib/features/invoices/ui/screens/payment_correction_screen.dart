import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_correction/payment_correction_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/correction_effect_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Admin's payment-type correction (`correctPayment`): the right
/// type, the paid amount for partial, a required reason, the debt before
/// and after, then a confirm dialog. The server keeps it in the audit
/// history and checks the permission again.
class PaymentCorrectionScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final SaleInvoiceId id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<PaymentCorrectionCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<PaymentCorrectionCubit, PaymentCorrectionState>(
      listenWhen: (_, s) => s is PaymentCorrectionDone,
      listener: (context, _) => context.canPop()
          ? context.pop(true)
          : context.goNamed(Routes.invoicesName),
      child: const _CorrectionView(),
    ),
  );
}

class _CorrectionView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PaymentCorrectionCubit>();
    final state = context.watch<PaymentCorrectionCubit>().state;
    final body = switch (state) {
      PaymentCorrectionLoading() || PaymentCorrectionDone() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 2),
      ),
      PaymentCorrectionLoadFailure(:final error)
          when error.type == ApiErrorType.notFound =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.receipt_long_outlined,
            title: l10n.invoiceNotFoundTitle,
            message: l10n.invoiceNotFoundMessage,
            actionLabel: l10n.backToInvoices,
            onAction: () => context.canPop()
                ? context.pop()
                : context.goNamed(Routes.invoicesName),
          ),
        ),
      PaymentCorrectionLoadFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      PaymentCorrectionLoadFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.invoiceLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final PaymentCorrectionReady s => _Form(state: s),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.correctionTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Form extends StatefulWidget {
  const new({required this.state});

  final PaymentCorrectionReady state;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final TextEditingController _paid;
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _paid = TextEditingController(text: widget.state.paidText);
  }

  @override
  void dispose() {
    _paid.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final cubit = context.read<PaymentCorrectionCubit>();
    if (!cubit.validate()) return;
    final s = cubit.state as PaymentCorrectionReady;
    final accepted = s.result as CorrectionAccepted;
    const formatter = MoneyFormatter();
    final confirmed = await showConfirmDialog(
      context: context,
      title: l10n.correctionConfirmTitle(l10n.paymentType(s.type)),
      message: l10n.correctionConfirmMessage(
        formatter.format(accepted.before.debtAdded),
        formatter.format(accepted.after.debtAdded),
      ),
      confirmLabel: l10n.correctionConfirmAction,
      cancelLabel: l10n.cancel,
    );
    if (confirmed) await cubit.save();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PaymentCorrectionCubit>();
    final s = widget.state;
    final i = s.details.invoice;
    final (issues, payment) = switch (s.result) {
      CorrectionRejected(:final issues, :final payment) => (issues, payment),
      CorrectionAccepted() => (
        const <CorrectionIssue>{},
        const <PaymentIssue>{},
      ),
    };
    final show = s.showErrors;
    final paidError = switch (s.paidError) {
      final code? => l10n.fieldError(code),
      null when !show && s.paidText.trim().isEmpty => null,
      null when payment.contains(PaymentIssue.paidNotPositive) =>
        l10n.paidMustBePositive,
      null when payment.contains(PaymentIssue.paidNotBelowTotal) =>
        l10n.paidMustBeBelowTotal,
      null => null,
    };
    final notices = [
      if (issues.contains(CorrectionIssue.hasReturns))
        l10n.correctionHasReturns,
      if (payment.contains(PaymentIssue.customerRequired))
        l10n.correctionCustomerRequired,
      if (show && issues.contains(CorrectionIssue.unchanged))
        l10n.correctionUnchanged,
    ];
    final error = s.error;
    const gap = SizedBox(height: KSpacing.s16);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            children: [
              Text(
                l10n.invoiceDetailsTitle(i.number),
                style: typo.title.copyWith(color: colors.ink),
              ),
              const SizedBox(height: KSpacing.s4),
              Text(
                '${i.customer?.name ?? l10n.walkInCustomer} · '
                '${l10n.correctionCurrent(l10n.paymentType(i.paymentType))}',
                style: typo.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: KSpacing.s12),
              // A later payment from the customer is a debt payment, not a
              // correction of how the sale was paid (Saleh 2026-12-10).
              Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: KSpacing.s20,
                    color: colors.muted,
                  ),
                  const SizedBox(width: KSpacing.s8),
                  Expanded(
                    child: Text(
                      l10n.correctionPaymentHint,
                      style: typo.label.copyWith(color: colors.muted),
                    ),
                  ),
                ],
              ),
              if (error != null) ...[
                gap,
                if (error.type == ApiErrorType.network)
                  StatusBanner.offline(onRetry: () => unawaited(_save()))
                else
                  StatusBanner(
                    message:
                        '${l10n.correctionSaveError}. '
                        '${l10n.errorMessage(error)}',
                  ),
              ],
              gap,
              Text(
                l10n.correctionNewType,
                style: typo.label.copyWith(color: colors.ink),
              ),
              const SizedBox(height: KSpacing.s8),
              SegmentedSwitch<PaymentType>(
                selected: s.type,
                onChanged: s.saving ? null : cubit.setType,
                options: [
                  for (final t in PaymentType.values)
                    SegmentOption(value: t, label: l10n.paymentType(t)),
                ],
              ),
              if (s.type == PaymentType.partial) ...[
                gap,
                MoneyField(
                  label: l10n.paidAmountLabel,
                  currency: i.currency,
                  controller: _paid,
                  errorText: paidError,
                  onChanged: cubit.setPaidText,
                ),
              ],
              for (final n in notices) ...[
                const SizedBox(height: KSpacing.s12),
                StatusBanner.notice(message: n),
              ],
              gap,
              AppTextField(
                label: l10n.correctionReasonLabel,
                hintText: l10n.correctionReasonHint,
                controller: _reason,
                maxLines: 3,
                enabled: !s.saving,
                errorText:
                    show && issues.contains(CorrectionIssue.reasonRequired)
                    ? l10n.correctionReasonRequired
                    : null,
                onChanged: cubit.setReason,
              ),
              gap,
              CorrectionEffectWidget(
                before: s.details.toCorrectable().current,
                after: s.after,
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: BorderDirectional(top: BorderSide(color: colors.border)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            child: AppButton(
              label: l10n.correctionSave,
              expand: true,
              isLoading: s.saving,
              onPressed: s.saving || issues.contains(CorrectionIssue.hasReturns)
                  ? null
                  : () => unawaited(_save()),
            ),
          ),
        ),
      ],
    );
  }
}
