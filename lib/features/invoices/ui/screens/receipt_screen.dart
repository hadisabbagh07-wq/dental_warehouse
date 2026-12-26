import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_share/receipt_share_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shown right after a sale is saved: the receipt as it will print.
/// Printing a sale arrives in its own slice, so "طباعة" is disabled for
/// now. A user who may not set up the printer is told to ask the admin when
/// none is set, and shares the receipt as a PDF instead.
/// [receipt] (the finalized invoice and the currency it was paid in) comes
/// with the navigation; a reopened link without it shows an empty state.
class ReceiptScreen extends StatelessWidget {
  const new({required this.receipt, super.key});

  final SaleReceipt? receipt;

  void _done(BuildContext context) =>
      context.canPop() ? context.pop() : context.goNamed(Routes.homeName);

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => sl<ReceiptShareCubit>(),
    child: BlocBuilder<ReceiptShareCubit, ReceiptShareState>(builder: _screen),
  );

  Widget _screen(BuildContext context, ReceiptShareState print) {
    final l10n = context.l10n;
    final r = receipt;
    final user = context.watch<SessionCubit>().state.user;
    final askAdmin =
        !print.printerSet && !(user?.can(Permission.managePrinter) ?? false);
    void share() => unawaited(
      context.read<ReceiptShareCubit>().share(
        InvoicePrintJob(invoice: r!.invoice, currency: r.currency),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.receiptTitle),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        top: false,
        child: r == null
            ? CenteredScroll(
                child: EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: l10n.receiptMissingTitle,
                  message: l10n.receiptMissingMessage,
                  actionLabel: l10n.receiptDone,
                  onAction: () => _done(context),
                ),
              )
            : ListView(
                padding: const EdgeInsetsDirectional.all(KSpacing.s16),
                children: [
                  StatusBanner.notice(
                    message: askAdmin
                        ? l10n.printerAskAdmin
                        : l10n.printComingSoon,
                  ),
                  if (print.failed) ...[
                    const SizedBox(height: KSpacing.s8),
                    StatusBanner(message: l10n.sharePdfFailed, onRetry: share),
                  ],
                  const SizedBox(height: KSpacing.s16),
                  Center(
                    child: ReceiptPaperWidget(
                      child: ReceiptWidget(
                        invoice: r.invoice,
                        currency: r.currency,
                      ),
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: r == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  KSpacing.s16,
                  KSpacing.s8,
                  KSpacing.s16,
                  KSpacing.s12,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (askAdmin)
                      AppButton(
                        label: l10n.sharePdf,
                        icon: Icons.share_rounded,
                        expand: true,
                        isLoading: print.sharing,
                        onPressed: share,
                      )
                    else
                      AppButton(
                        label: l10n.printReceipt,
                        icon: Icons.print_outlined,
                        expand: true,
                        // Printing a sale arrives in its own slice.
                        onPressed: null,
                      ),
                    const SizedBox(height: KSpacing.s8),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: l10n.newInvoice,
                            icon: Icons.add_rounded,
                            variant: AppButtonVariant.secondary,
                            expand: true,
                            onPressed: () => context.pushReplacementNamed(
                              Routes.newSaleName,
                            ),
                          ),
                        ),
                        const SizedBox(width: KSpacing.s8),
                        Expanded(
                          child: AppButton(
                            label: l10n.receiptDone,
                            icon: Icons.check_rounded,
                            variant: AppButtonVariant.ghost,
                            expand: true,
                            onPressed: () => _done(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// What the sale hands to the receipt: the finalized invoice and the
/// currency the customer paid in.
typedef SaleReceipt = ({InvoiceModel invoice, Currency currency});
