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
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_state.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_line_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_pending_card_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_settlement_picker_widget.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Returns goods from a final invoice on the server: tap each line back
/// (saved at once), choose the settlement, then reissue. On success it
/// closes with the new invoice's id; the invoice page opens it.
class SaleReturnScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final cubit = sl<SaleReturnCubit>(
        param1: id,
        param2: MoneyCurrency.of(context.read<CurrencyCubit>().state),
      );
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<SaleReturnCubit, SaleReturnState>(
      listenWhen: (_, s) => s is SaleReturnDone,
      listener: (context, s) {
        final fresh = (s as SaleReturnDone).invoice;
        if (context.canPop()) {
          context.pop(fresh.id);
        } else {
          context.goNamed(
            Routes.invoiceDetailsName,
            pathParameters: {'id': '${fresh.id}'},
          );
        }
      },
      child: const _ReturnView(),
    ),
  );
}

/// The message for a failed tap or reissue (per-action `403`).
String returnErrorText(
  AppLocalizations l10n,
  ApiError error,
  ReturnAction? action,
) => switch ((action, error)) {
  (ReturnAction.returnItem, ApiError(type: ApiErrorType.permission)) =>
    l10n.returnForbidden,
  _ => l10n.errorMessage(error),
};

class _ReturnView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleReturnCubit>();
    final state = context.watch<SaleReturnCubit>().state;
    void back() =>
        context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);
    final body = switch (state) {
      SaleReturnLoading() || SaleReturnDone() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      SaleReturnFailure(:final error)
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
      SaleReturnFailure(:final error)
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
      SaleReturnFailure(:final error) when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      SaleReturnFailure(:final error) => CenteredScroll(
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

  /// The scan only finds the line; "إرجاع" returns it as always.
  Future<void> _scan(BuildContext context) async {
    final cubit = context.read<SaleReturnCubit>();
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: const ScanRequestModel.returns(),
    );
    if (outcome?.open case final product? when !cubit.isClosed) {
      cubit.scanned(product.id, product.name, unitId: product.matchedUnit?.id);
    }
  }

  /// Why the scanned product cannot be returned here.
  String? _scanMessage(AppLocalizations l10n) => switch ((
    state.scanned,
    state.scannedLine,
  )) {
    (null, _) => null,
    (final scanned?, null) => l10n.returnScanNotOnInvoice(scanned.name),
    (_, final line?) when line.returnableQuantity < 1 => l10n.returnScanAllBack(
      l10n.itemInUnit(line.productName, line.unitName),
    ),
    _ => null,
  };

  Future<void> _return(BuildContext context, InvoiceItemModel item) async {
    final l10n = context.l10n;
    final cubit = context.read<SaleReturnCubit>();
    final ok = await showConfirmDialog(
      context: context,
      title: l10n.returnItemConfirmTitle(
        state.quantityOf(item),
        l10n.itemInUnit(item.productName, item.unitName),
      ),
      message: l10n.returnItemConfirmMessage,
      confirmLabel: l10n.returnItemAction,
      cancelLabel: l10n.cancel,
      confirmIcon: Icons.undo_rounded,
      confirmVariant: AppButtonVariant.primary,
    );
    if (ok) await cubit.returnItem(item.id);
  }

  Future<void> _reissue(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<SaleReturnCubit>();
    final ok = await showConfirmDialog(
      context: context,
      title: l10n.returnReissueConfirmTitle,
      message: l10n.returnReissueConfirmMessage(state.invoice.invoiceNumber),
      confirmLabel: l10n.returnReissueConfirm,
      cancelLabel: l10n.cancel,
      confirmIcon: null,
      confirmVariant: AppButtonVariant.primary,
    );
    if (ok) await cubit.reissue();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<SaleReturnCubit>();
    final currency = context.watch<CurrencyCubit>().state;
    final s = state;
    final i = s.invoice;
    final error = s.error;
    final idle = !s.busy;
    final pending = s.pending;
    final anyLeft = i.items.any((line) => line.returnableQuantity > 0);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            children: [
              Text(
                l10n.invoiceDetailsTitle(i.invoiceNumber),
                style: typo.title.copyWith(color: colors.ink),
              ),
              const SizedBox(height: KSpacing.s4),
              Text(
                i.customer?.name ?? l10n.walkInCustomer,
                style: typo.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: KSpacing.s12),
              Text(
                anyLeft ? l10n.returnPickHint : l10n.returnNothingLeft,
                style: typo.label.copyWith(color: colors.muted),
              ),
              if (anyLeft) ...[
                const SizedBox(height: KSpacing.s12),
                AppButton(
                  label: l10n.scanBarcodeAction,
                  icon: Icons.qr_code_scanner_rounded,
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: idle ? () => unawaited(_scan(context)) : null,
                ),
              ],
              if (_scanMessage(l10n) case final message?) ...[
                const SizedBox(height: KSpacing.s12),
                StatusBanner.notice(message: message),
              ],
              if (error != null) ...[
                const SizedBox(height: KSpacing.s12),
                // Never retried for the user: a money POST may have landed.
                if (error.type == ApiErrorType.network)
                  const StatusBanner.offline()
                else
                  StatusBanner(
                    message: returnErrorText(l10n, error, s.failedAction),
                  ),
              ],
              for (final item in s.lines) ...[
                const SizedBox(height: KSpacing.s12),
                ReturnLineWidget(
                  item: item,
                  currency: currency,
                  quantity: s.quantityOf(item),
                  busy: s.busyItem == item.id,
                  found: s.scannedLine?.id == item.id,
                  onChanged: idle ? (q) => cubit.setQuantity(item.id, q) : null,
                  onReturn: idle
                      ? () => unawaited(_return(context, item))
                      : null,
                ),
              ],
              if (pending != null) ...[
                const SizedBox(height: KSpacing.s16),
                ReturnPendingCardWidget(pending: pending, currency: currency),
                const SizedBox(height: KSpacing.s12),
                ReturnSettlementPickerWidget(
                  state: s,
                  onSettlement: idle ? cubit.setSettlement : null,
                  onCurrency: idle ? cubit.setRefundCurrency : null,
                  onMethod: idle ? cubit.setRefundMethod : null,
                ),
              ],
            ],
          ),
        ),
        if (pending != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              border: BorderDirectional(top: BorderSide(color: colors.border)),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(KSpacing.s16),
              child: AppButton(
                label: l10n.returnReissue,
                icon: Icons.autorenew_rounded,
                expand: true,
                isLoading: s.reissuing,
                onPressed: s.canReissue
                    ? () => unawaited(_reissue(context))
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}
