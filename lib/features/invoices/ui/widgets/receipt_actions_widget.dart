import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_print/receipt_print_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The buttons under a receipt: print it (or set the printer up when this
/// device has none), share it as a PDF, start a new invoice, or leave.
class ReceiptActionsWidget extends StatelessWidget {
  const new({
    required this.state,
    required this.onDone,
    this.onNewInvoice,
    super.key,
  });

  final ReceiptPrintState state;
  final VoidCallback onDone;
  final VoidCallback? onNewInvoice;

  static Future<void> _setUpPrinter(BuildContext context) async {
    final cubit = context.read<ReceiptPrintCubit>();
    await context.pushNamed<void>(Routes.printerSettingsName);
    if (!cubit.isClosed) cubit.refreshPrinter();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ReceiptPrintCubit>();
    final done = AppButton(
      label: l10n.receiptDone,
      icon: Icons.check_rounded,
      variant: AppButtonVariant.ghost,
      expand: true,
      onPressed: onDone,
    );
    return SafeArea(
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
            if (state.printerSet)
              AppButton(
                label: switch (state.printed) {
                  _ when state.secondCopyLeft => l10n.printSecondCopy,
                  null => l10n.printReceipt(state.copies),
                  PrintFailed() => l10n.retry,
                  PrintDone() => l10n.reprintReceipt,
                },
                icon: Icons.print_outlined,
                expand: true,
                isLoading: state.printing,
                onPressed: cubit.print,
              )
            else
              AppButton(
                label: l10n.printerSetUp,
                icon: Icons.print_outlined,
                expand: true,
                onPressed: () => unawaited(_setUpPrinter(context)),
              ),
            const SizedBox(height: KSpacing.s8),
            AppButton(
              label: l10n.sharePdf,
              icon: Icons.share_rounded,
              variant: AppButtonVariant.secondary,
              expand: true,
              isLoading: state.sharing,
              onPressed: cubit.share,
            ),
            const SizedBox(height: KSpacing.s8),
            if (onNewInvoice case final onNew?)
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: l10n.newInvoice,
                      icon: Icons.add_rounded,
                      variant: AppButtonVariant.secondary,
                      expand: true,
                      onPressed: onNew,
                    ),
                  ),
                  const SizedBox(width: KSpacing.s8),
                  Expanded(child: done),
                ],
              )
            else
              done,
          ],
        ),
      ),
    );
  }
}
