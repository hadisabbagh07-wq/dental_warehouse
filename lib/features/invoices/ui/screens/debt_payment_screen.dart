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
import 'package:dental_warehouse/core/utils/amount_text_formatter.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/debt_payment/debt_payment_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/payment_receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/debt_payment_form_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "تسديد دين": records one payment on a final invoice that still has a
/// remaining amount (`POST /invoices/{id}/payments`). The invoice keeps its
/// number; the server checks the amount and computes what is left. On
/// success it closes with a [DebtReceipt]; the invoice page shows it.
class DebtPaymentScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final cubit = sl<DebtPaymentCubit>(
        param1: id,
        param2: MoneyCurrency.of(context.read<CurrencyCubit>().state),
      );
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<DebtPaymentCubit, DebtPaymentState>(
      listenWhen: (_, s) => s is DebtPaymentDone,
      listener: (context, s) {
        final done = s as DebtPaymentDone;
        final receipt = (
          payment: done.payment,
          invoice: done.invoice,
          customerName: done.customerName,
        );
        if (context.canPop()) {
          context.pop(receipt);
        } else {
          context.goNamed(
            Routes.paymentReceiptName,
            pathParameters: {'id': '$id'},
            extra: receipt,
          );
        }
      },
      child: const _PaymentView(),
    ),
  );
}

/// The message for a failed payment (the worker's `403` has its own).
String debtPaymentErrorText(AppLocalizations l10n, ApiError error) =>
    switch (error) {
      ApiError(type: ApiErrorType.permission) => l10n.debtPayForbidden,
      _ => l10n.errorMessage(error),
    };

class _PaymentView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<DebtPaymentCubit>();
    final state = context.watch<DebtPaymentCubit>().state;
    void back() =>
        context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);
    final body = switch (state) {
      DebtPaymentLoading() || DebtPaymentDone() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      DebtPaymentFailure(:final error)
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
      DebtPaymentFailure(:final error)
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
      DebtPaymentFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      DebtPaymentFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.invoiceLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      DebtPaymentReady(:final invoice)
          when invoice.status != InvoiceStatus.finalized ||
              invoice.payment.due.usd.isZero =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: l10n.debtNothingDue,
            message: l10n.invoiceDetailsTitle(invoice.invoiceNumber),
            actionLabel: l10n.backToInvoices,
            onAction: back,
          ),
        ),
      final DebtPaymentReady s => _Form(state: s),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.debtPayTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Form extends StatelessWidget {
  const new({required this.state});

  final DebtPaymentReady state;

  Future<void> _pay(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<DebtPaymentCubit>();
    final ok = await showConfirmDialog(
      context: context,
      title: l10n.debtPayConfirmTitle(
        const MoneyFormatter().formatValueInText(state.amount!),
      ),
      message: l10n.debtPayConfirmMessage(state.invoice.invoiceNumber),
      confirmLabel: l10n.debtPaySubmit,
      cancelLabel: l10n.cancel,
      confirmIcon: null,
      confirmVariant: AppButtonVariant.primary,
    );
    if (ok) await cubit.pay();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final error = state.error;
    final amountErrors = error?.errorsFor('amount') ?? const <String>[];
    // A field error from the server (an amount over what is left) shows
    // under the field; anything else in a banner. Never retried for the
    // user: a payment may have landed.
    final banner = error == null || amountErrors.isNotEmpty
        ? null
        : error.type == ApiErrorType.network
        ? const StatusBanner.offline()
        : StatusBanner(message: debtPaymentErrorText(l10n, error));
    return Column(
      children: [
        Expanded(
          child: ListView(
            // Extra room at the end so the hint clears the button bar.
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
              DebtPaymentFormWidget(
                state: state,
                serverAmountError: amountErrors.firstOrNull,
                formatAmount: (text) =>
                    AmountTextFormatter(state.currency.currency)
                        .formatEditUpdate(
                          TextEditingValue.empty,
                          TextEditingValue(text: text),
                        )
                        .text,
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
              label: l10n.debtPaySubmit,
              icon: Icons.payments_outlined,
              expand: true,
              isLoading: state.saving,
              onPressed: state.canPay ? () => unawaited(_pay(context)) : null,
            ),
          ),
        ),
      ],
    );
  }
}
