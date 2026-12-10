import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_breakdown_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_line_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Returns goods from a saved sale (`createReturn`): quantities capped at
/// what is still returnable, the breakdown (debt first, then cash), then
/// "تأكيد الإرجاع" and the return receipt.
class SaleReturnScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final SaleInvoiceId id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<SaleReturnCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<SaleReturnCubit, SaleReturnState>(
      listenWhen: (_, s) => s is SaleReturnDone,
      // Back to the invoice with the result: it reloads, then opens the
      // receipt (a replaced route's result would never reach it).
      listener: (context, s) {
        final done = s as SaleReturnDone;
        final data = (saved: done.saved, details: done.details);
        if (context.canPop()) {
          context.pop(data);
        } else {
          context.goNamed(
            Routes.returnReceiptName,
            pathParameters: {'id': '${id.value}'},
            extra: data,
          );
        }
      },
      child: const _ReturnView(),
    ),
  );
}

class _ReturnView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleReturnCubit>();
    final state = context.watch<SaleReturnCubit>().state;
    final body = switch (state) {
      SaleReturnLoading() || SaleReturnDone() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      SaleReturnLoadFailure(:final error)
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
      SaleReturnLoadFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      SaleReturnLoadFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.invoiceLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final SaleReturnReady s => _Picker(state: s),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.returnTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Picker extends StatelessWidget {
  const new({required this.state});

  final SaleReturnReady state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<SaleReturnCubit>();
    final d = state.details;
    final returnable = d.toReturnable().lines;
    final error = state.error;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            children: [
              Text(
                l10n.invoiceDetailsTitle(d.invoice.number),
                style: typo.title.copyWith(color: colors.ink),
              ),
              const SizedBox(height: KSpacing.s4),
              Text(
                d.invoice.customer?.name ?? l10n.walkInCustomer,
                style: typo.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: KSpacing.s12),
              Text(
                l10n.returnPickHint,
                style: typo.label.copyWith(color: colors.muted),
              ),
              if (error != null) ...[
                const SizedBox(height: KSpacing.s12),
                if (error.type == ApiErrorType.network)
                  StatusBanner.offline(onRetry: cubit.confirm)
                else if (error.code == ReturnErrorCodes.invalidReturn)
                  StatusBanner(message: l10n.returnInvoiceChanged)
                else
                  StatusBanner(
                    message:
                        '${l10n.returnSaveError}. ${l10n.errorMessage(error)}',
                    onRetry: cubit.confirm,
                  ),
              ],
              for (final (i, line) in d.invoice.lines.indexed) ...[
                const SizedBox(height: KSpacing.s12),
                ReturnLineWidget(
                  line: line,
                  returnable: returnable[i],
                  quantity: state.quantities[returnable[i].lineId] ?? 0,
                  onChanged: state.saving
                      ? null
                      : (q) => cubit.setQuantity(returnable[i].lineId, q),
                ),
              ],
              const SizedBox(height: KSpacing.s16),
              ReturnBreakdownWidget(settled: state.settled),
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
              label: l10n.returnConfirm,
              icon: Icons.undo_rounded,
              expand: true,
              isLoading: state.saving,
              onPressed: state.settled == null || state.saving
                  ? null
                  : () => unawaited(cubit.confirm()),
            ),
          ),
        ),
      ],
    );
  }
}
