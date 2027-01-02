import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/side_by_side.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_state.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/payment_receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_amounts_card_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_lines_card_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/reprint_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_pending_card_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_settled_card_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// One invoice as the server has it: status and payment badges, amounts
/// in the app's display currency, lines, and a link to the invoice it
/// replaced or that replaced it. Another seller's invoice (`403`) says so.
/// Returns need `createReturn` and "تسديد دين" `recordPayment` (admin).
class InvoiceDetailsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<InvoiceDetailsCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: const _DetailsView(),
  );
}

class _DetailsView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<InvoiceDetailsCubit>();
    final state = context.watch<InvoiceDetailsCubit>().state;

    void back() =>
        context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);

    final body = switch (state) {
      InvoiceDetailsLoading() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      InvoiceDetailsFailure(:final error)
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
      InvoiceDetailsFailure(:final error)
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
      InvoiceDetailsFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      InvoiceDetailsFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.invoiceLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final InvoiceDetailsSuccess s => _Details(state: s),
    };

    final number = switch (state) {
      InvoiceDetailsSuccess(:final invoice) => invoice.invoiceNumber,
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          number == null ? l10n.navInvoices : l10n.invoiceDetailsTitle(number),
        ),
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Details extends StatelessWidget {
  const new({required this.state});

  final InvoiceDetailsSuccess state;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  /// Opens the linked invoice, then reloads this one.
  Future<void> _openInvoice(BuildContext context, InvoiceRefModel ref) async {
    final cubit = context.read<InvoiceDetailsCubit>();
    await context.pushNamed<Object?>(
      Routes.invoiceDetailsName,
      pathParameters: {'id': '${ref.id}'},
    );
    unawaited(cubit.refresh());
  }

  /// Opens the return; when it reissued, reloads this (now replaced)
  /// invoice and opens the new one.
  Future<void> _openReturn(BuildContext context, int id) async {
    final cubit = context.read<InvoiceDetailsCubit>();
    final router = GoRouter.of(context);
    final fresh = await router.pushNamed<int>(
      Routes.saleReturnName,
      pathParameters: {'id': '$id'},
    );
    unawaited(cubit.refresh());
    if (fresh != null) {
      await router.pushNamed<Object?>(
        Routes.invoiceDetailsName,
        pathParameters: {'id': '$fresh'},
      );
      unawaited(cubit.refresh());
    }
  }

  /// Opens "تسديد دين"; after a payment, reloads this invoice and shows
  /// the payment receipt.
  Future<void> _openPayment(BuildContext context, int id) async {
    final cubit = context.read<InvoiceDetailsCubit>();
    final router = GoRouter.of(context);
    final receipt = await router.pushNamed<DebtReceipt>(
      Routes.debtPaymentName,
      pathParameters: {'id': '$id'},
    );
    if (receipt == null) return;
    unawaited(cubit.refresh());
    await router.pushNamed<Object?>(
      Routes.paymentReceiptName,
      pathParameters: {'id': '$id'},
      extra: receipt,
    );
  }

  /// Opens "حالة الدفع"; after a change, reloads this invoice.
  Future<void> _openStatus(BuildContext context, int id) async {
    final cubit = context.read<InvoiceDetailsCubit>();
    final changed = await context.pushNamed<bool>(
      Routes.paymentStatusName,
      pathParameters: {'id': '$id'},
    );
    if (changed ?? false) unawaited(cubit.refresh());
  }

  /// Asks for one or two copies, then opens the receipt of [invoice],
  /// which prints them.
  static Future<void> _reprint(
    BuildContext context,
    InvoiceModel invoice,
  ) async {
    final copies = await showReprintSheet(context);
    if (copies == null || !context.mounted) return;
    final receipt = (
      invoice: invoice,
      currency: invoice.receiptCurrency,
      copies: copies,
      isReprint: true,
    );
    await context.pushNamed<Object?>(
      Routes.saleReceiptName,
      pathParameters: {'id': '${invoice.id}'},
      extra: receipt,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<InvoiceDetailsCubit>();
    final currency = context.watch<CurrencyCubit>().state;
    final i = state.invoice;
    final stale = state.staleError;
    final at = i.finalizedAt ?? i.createdAt;
    final replaces = i.reissue.replaces;
    final replacedBy = i.reissue.replacedBy;
    final user = context.watch<SessionCubit>().state.user;
    final canReturn = user?.can(Permission.createReturn) ?? false;
    final canPay = user?.can(Permission.recordPayment) ?? false;
    final canChangeStatus = user?.can(Permission.changePaymentStatus) ?? false;
    // Not while a return is pending: it changes what is owed.
    final statusButton =
        canChangeStatus &&
            state.pending == null &&
            (i.paymentStatusChanges.isNotEmpty || i.debtNeedsCustomer)
        ? AppButton(
            label: l10n.paymentStatusAction,
            icon: Icons.published_with_changes_rounded,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => unawaited(_openStatus(context, i.id)),
          )
        : null;
    final printButton = i.hasReceipt
        ? AppButton(
            label: l10n.reprintReceipt,
            icon: Icons.print_outlined,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => unawaited(_reprint(context, i)),
          )
        : null;

    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        children: [
          if (stale != null) ...[
            if (stale.type == ApiErrorType.network)
              StatusBanner.offline(onRetry: cubit.refresh)
            else
              StatusBanner(
                message: l10n.errorMessage(stale),
                onRetry: cubit.refresh,
              ),
            const SizedBox(height: KSpacing.s12),
          ],
          Text(
            i.customer?.name ?? l10n.walkInCustomer,
            style: typo.headline.copyWith(color: colors.ink),
          ),
          if (i.customer?.shopName case final shop? when shop.isNotEmpty) ...[
            const SizedBox(height: KSpacing.s4),
            Text(shop, style: typo.body.copyWith(color: colors.muted)),
          ],
          const SizedBox(height: KSpacing.s8),
          InvoiceBadgesWidget(invoice: i),
          if (replacedBy != null) ...[
            const SizedBox(height: KSpacing.s12),
            AppButton(
              label: l10n.invoiceReplacedBy(replacedBy.invoiceNumber),
              icon: Icons.swap_horiz_rounded,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: () => unawaited(_openInvoice(context, replacedBy)),
            ),
          ],
          if (replaces != null) ...[
            const SizedBox(height: KSpacing.s12),
            AppButton(
              label: l10n.invoiceReplaces(replaces.invoiceNumber),
              icon: Icons.history_rounded,
              variant: AppButtonVariant.ghost,
              expand: true,
              onPressed: () => unawaited(_openInvoice(context, replaces)),
            ),
          ],
          if (state.pending case final pending?) ...[
            // Items were returned but the invoice was not reissued yet.
            const SizedBox(height: KSpacing.s12),
            ReturnPendingCardWidget(pending: pending, currency: currency),
            if (canReturn) ...[
              const SizedBox(height: KSpacing.s12),
              AppButton(
                label: l10n.returnContinueReissue,
                icon: Icons.autorenew_rounded,
                expand: true,
                onPressed: () => unawaited(_openReturn(context, i.id)),
              ),
            ],
          ] else if (canReturn &&
              i.status == InvoiceStatus.finalized &&
              i.returns.isWindowOpen &&
              i.items.any((line) => line.returnableQuantity > 0)) ...[
            const SizedBox(height: KSpacing.s12),
            AppButton(
              label: l10n.invoiceReturnAction,
              icon: Icons.undo_rounded,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: () => unawaited(_openReturn(context, i.id)),
            ),
          ],
          // Not while a return waits for its reissue: the reissue changes
          // what is owed.
          if (canPay &&
              state.pending == null &&
              i.status == InvoiceStatus.finalized &&
              !i.payment.due.usd.isZero) ...[
            const SizedBox(height: KSpacing.s12),
            AppButton(
              label: l10n.debtPayAction,
              icon: Icons.payments_outlined,
              expand: true,
              onPressed: () => unawaited(_openPayment(context, i.id)),
            ),
          ],
          if (statusButton != null || printButton != null) ...[
            const SizedBox(height: KSpacing.s12),
            SideBySide(children: [?statusButton, ?printButton]),
          ],
          const SizedBox(height: KSpacing.s16),
          InvoiceAmountsCardWidget(
            invoice: i,
            currency: currency,
            movedTo: i.status == InvoiceStatus.replaced ? replacedBy : null,
            onOpenMoved: replacedBy == null
                ? null
                : () => unawaited(_openInvoice(context, replacedBy)),
          ),
          for (final r in state.returns) ...[
            const SizedBox(height: KSpacing.s12),
            ReturnSettledCardWidget(returned: r, currency: currency),
          ],
          if (i.items.isNotEmpty) ...[
            const SizedBox(height: KSpacing.s12),
            InvoiceLinesCardWidget(invoice: i, currency: currency),
          ],
          const SizedBox(height: KSpacing.s12),
          InfoCard(
            title: l10n.invoiceInfoSection,
            children: [
              if (at != null)
                InfoLine(
                  label: l10n.invoiceDateLabel,
                  value: _date.format(at.toLocal()),
                  ltr: true,
                ),
              if (i.seller?.name case final seller?)
                InfoLine(label: l10n.receiptSeller, value: seller),
              InfoLine(
                label: l10n.receiptRate,
                value: const MoneyFormatter().rateValue(i.exchangeRate),
                ltr: true,
              ),
              if (i.notes case final notes? when notes.isNotEmpty)
                InfoLine(label: l10n.notesLabel, value: notes),
            ],
          ),
        ],
      ),
    );
  }
}
