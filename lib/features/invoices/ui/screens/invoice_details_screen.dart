import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/return_receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_amounts_card_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_lines_card_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_returns_card_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// One saved sale: lines with returned quantities, amounts in both
/// currencies, what it still owes (everyone, D8) and its returns.
/// "إرجاع مواد" needs `createReturn`; "تصحيح طريقة الدفع" and
/// "سجل التعديلات" need `correctPayment`. The server checks them again.
class InvoiceDetailsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final SaleInvoiceId id;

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
    final user = context.watch<SessionCubit>().state.user;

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
            onAction: () => context.canPop()
                ? context.pop()
                : context.goNamed(Routes.invoicesName),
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
      final InvoiceDetailsSuccess s when user != null => _Details(
        state: s,
        user: user,
      ),
      InvoiceDetailsSuccess() => const SizedBox.shrink(),
    };

    final number = switch (state) {
      InvoiceDetailsSuccess(:final details) => details.invoice.number,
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
  const new({required this.state, required this.user});

  final InvoiceDetailsSuccess state;
  final AppUserModel user;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  /// Opens a return, correction or audit page, then reloads the invoice.
  /// A saved return comes back as its receipt data: show the receipt.
  Future<void> _open(BuildContext context, String route) async {
    final cubit = context.read<InvoiceDetailsCubit>();
    final params = {'id': '${cubit.id.value}'};
    final result = await context.pushNamed<Object?>(
      route,
      pathParameters: params,
    );
    unawaited(cubit.refresh());
    if (result is ReturnReceiptData && context.mounted) {
      await context.pushNamed<Object?>(
        Routes.returnReceiptName,
        pathParameters: params,
        extra: result,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<InvoiceDetailsCubit>();
    final d = state.details;
    final i = d.invoice;
    final stale = state.staleError;
    final canReturn =
        user.can(Permission.createReturn) &&
        d.returnStatus != ReturnStatus.full;
    final canCorrect = user.can(Permission.correctPayment);

    return Column(
      children: [
        Expanded(
          child: ListView(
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
              const SizedBox(height: KSpacing.s8),
              Wrap(
                spacing: KSpacing.s8,
                runSpacing: KSpacing.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PaymentTypeBadgeWidget(type: i.paymentType),
                  ReturnStatusBadgeWidget(status: d.returnStatus),
                  if (d.corrected)
                    Text(
                      l10n.invoiceCorrected,
                      style: typo.label.copyWith(color: colors.muted),
                    ),
                ],
              ),
              const SizedBox(height: KSpacing.s16),
              InvoiceAmountsCardWidget(details: d),
              const SizedBox(height: KSpacing.s12),
              InvoiceLinesCardWidget(details: d),
              if (d.returns.isNotEmpty) ...[
                const SizedBox(height: KSpacing.s12),
                InvoiceReturnsCardWidget(returns: d.returns),
              ],
              const SizedBox(height: KSpacing.s12),
              InfoCard(
                title: l10n.invoiceInfoSection,
                children: [
                  InfoLine(
                    label: l10n.invoiceDateLabel,
                    value: _date.format(i.createdAt.toLocal()),
                    ltr: true,
                  ),
                  if (i.createdByName case final seller?)
                    InfoLine(label: l10n.receiptSeller, value: seller),
                  InfoLine(
                    label: l10n.salePriceTierLabel,
                    value: switch (i.tier) {
                      PriceTier.student => l10n.studentPriceShort,
                      _ => l10n.retailPriceShort,
                    },
                  ),
                  InfoLine(
                    label: l10n.receiptRate,
                    value: const MoneyFormatter().rate(i.rate),
                    ltr: true,
                  ),
                ],
              ),
            ],
          ),
        ),
        if (canReturn || canCorrect)
          _Actions(
            onReturn: canReturn
                ? () => unawaited(_open(context, Routes.invoiceReturnName))
                : null,
            onCorrect: canCorrect && d.returns.isEmpty
                ? () => unawaited(_open(context, Routes.invoiceCorrectionName))
                : null,
            onAudit: canCorrect && d.corrected
                ? () => unawaited(_open(context, Routes.invoiceAuditName))
                : null,
          ),
      ],
    );
  }
}

/// The page's actions, pinned under the content. Each shows only when the
/// user may use it and the invoice allows it.
class _Actions extends StatelessWidget {
  const new({this.onReturn, this.onCorrect, this.onAudit});

  final VoidCallback? onReturn;
  final VoidCallback? onCorrect;
  final VoidCallback? onAudit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final buttons = [
      if (onReturn case final f?)
        AppButton(
          label: l10n.invoiceReturnAction,
          icon: Icons.undo_rounded,
          expand: true,
          onPressed: f,
        ),
      if (onCorrect case final f?)
        AppButton(
          label: l10n.invoiceCorrectAction,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: f,
        ),
      if (onAudit case final f?)
        AppButton(
          label: l10n.invoiceAuditAction,
          variant: AppButtonVariant.ghost,
          expand: true,
          onPressed: f,
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: BorderDirectional(top: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          KSpacing.s16,
          KSpacing.s12,
          KSpacing.s16,
          KSpacing.s12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (n, b) in buttons.indexed) ...[
              if (n > 0) const SizedBox(height: KSpacing.s8),
              b,
            ],
          ],
        ),
      ),
    );
  }
}
