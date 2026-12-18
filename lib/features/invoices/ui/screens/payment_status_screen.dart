import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_method_switch_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_status_form_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "حالة الدفع" (admin, final invoices): marks the invoice "مدفوعة" or
/// "دين" with `PATCH /invoices/{id}/payment-status`. The confirm dialog
/// shows the exact server amount; a `422` shows the server's message. On
/// success it closes with `true` and the invoice page reloads.
class PaymentStatusScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final cubit = sl<PaymentStatusCubit>(
        param1: id,
        param2: MoneyCurrency.of(context.read<CurrencyCubit>().state),
      );
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<PaymentStatusCubit, PaymentStatusState>(
      listenWhen: (_, s) => s is PaymentStatusDone,
      listener: (context, _) {
        if (context.canPop()) {
          context.pop(true);
        } else {
          context.goNamed(
            Routes.invoiceDetailsName,
            pathParameters: {'id': '$id'},
          );
        }
      },
      child: const _StatusView(),
    ),
  );
}

/// The message for a failed change (a `403` has its own).
String paymentStatusErrorText(AppLocalizations l10n, ApiError error) =>
    switch (error) {
      ApiError(type: ApiErrorType.permission) => l10n.paymentStatusForbidden,
      _ => l10n.errorMessage(error),
    };

class _StatusView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PaymentStatusCubit>();
    final state = context.watch<PaymentStatusCubit>().state;
    void back() =>
        context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);
    final body = switch (state) {
      PaymentStatusLoading() || PaymentStatusDone() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      PaymentStatusFailure(:final error)
          when error.type == ApiErrorType.notFound =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.receipt_long_outlined,
            title: l10n.invoiceNotFoundTitle,
            message: l10n.invoiceNotFoundMessage,
            actionLabel: l10n.backToInvoices,
            onAction: back,
          ),
        ),
      PaymentStatusFailure(:final error)
          when error.type == ApiErrorType.permission =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: l10n.invoiceForeignTitle,
            message: l10n.invoiceForeignMessage,
            actionLabel: l10n.backToInvoices,
            onAction: back,
          ),
        ),
      PaymentStatusFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      PaymentStatusFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.invoiceLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      PaymentStatusReady(:final invoice)
          when invoice.paymentStatusChanges.isEmpty &&
              !invoice.debtNeedsCustomer =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.info_outline_rounded,
            title: l10n.paymentStatusNothing,
            message: l10n.invoiceDetailsTitle(invoice.invoiceNumber),
            actionLabel: l10n.backToInvoices,
            onAction: back,
          ),
        ),
      final PaymentStatusReady s => _Form(state: s),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.paymentStatusTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Form extends StatelessWidget {
  const new({required this.state});

  final PaymentStatusReady state;

  Future<void> _submit(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<PaymentStatusCubit>();
    const money = MoneyFormatter();
    final number = state.invoice.invoiceNumber;
    final paid = state.change == PaymentStatusChange.paid;
    final ok = await showConfirmDialog(
      context: context,
      title: paid
          ? l10n.paymentStatusConfirmPaidTitle(
              money.formatValueInText(state.dueAmount),
            )
          : l10n.paymentStatusConfirmUnpaidTitle(
              money.formatValueInText(state.paidAmount),
            ),
      message: paid
          ? l10n.paymentStatusConfirmPaidMessage(
              number,
              paymentMethodLabel(l10n, state.method),
            )
          : l10n.paymentStatusConfirmUnpaidMessage(number),
      confirmLabel: l10n.paymentStatusConfirm,
      cancelLabel: l10n.cancel,
      confirmIcon: null,
      confirmVariant: paid ? AppButtonVariant.primary : AppButtonVariant.danger,
    );
    if (ok) await cubit.submit();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final error = state.error;
    final paid = state.change == PaymentStatusChange.paid;
    // Never retried for the user: the change may have landed.
    final banner = error == null
        ? null
        : error.type == ApiErrorType.network
        ? const StatusBanner.offline()
        : StatusBanner(message: paymentStatusErrorText(l10n, error));
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KSpacing.s16,
              KSpacing.s16,
              KSpacing.s16,
              KSpacing.s32,
            ),
            children: [
              if (banner != null) ...[
                banner,
                const SizedBox(height: KSpacing.s12),
              ],
              PaymentStatusFormWidget(state: state),
            ],
          ),
        ),
        // A walk-in invoice with nothing due: nothing to send.
        if (state.invoice.paymentStatusChanges.isNotEmpty)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              border: BorderDirectional(top: BorderSide(color: colors.border)),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(KSpacing.s16),
              child: AppButton(
                label: paid
                    ? l10n.paymentStatusSubmitPaid
                    : l10n.paymentStatusSubmitUnpaid,
                icon: paid ? Icons.done_all_rounded : Icons.money_off_rounded,
                variant: paid
                    ? AppButtonVariant.primary
                    : AppButtonVariant.danger,
                expand: true,
                isLoading: state.saving,
                onPressed: state.canSubmit
                    ? () => unawaited(_submit(context))
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}
