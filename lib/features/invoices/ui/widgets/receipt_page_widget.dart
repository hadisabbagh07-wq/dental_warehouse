import 'dart:async';
import 'dart:math';

import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/print_failure_text.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_print/receipt_print_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/print_job_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_actions_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// A receipt as it prints, with "طباعة" and "مشاركة PDF" under it. With
/// [copies] and a printer on this device, it prints as it opens. A print
/// that fails says why and, with [failedText], that the invoice or the
/// payment is saved all the same.
class ReceiptPageWidget extends StatelessWidget {
  const new({
    required this.title,
    required this.job,
    required this.onDone,
    this.copies = 0,
    this.failedText,
    this.onNewInvoice,
    super.key,
  });

  final String title;
  final PrintJob job;

  /// How many copies print as the page opens; 0 waits for "طباعة".
  final int copies;
  final String Function(String reason)? failedText;
  final VoidCallback onDone;

  /// "فاتورة جديدة", right after a sale.
  final VoidCallback? onNewInvoice;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<ReceiptPrintCubit>(param1: job, param2: max(copies, 1));
      if (copies > 0) unawaited(cubit.print());
      return cubit;
    },
    child: BlocConsumer<ReceiptPrintCubit, ReceiptPrintState>(
      listenWhen: (a, b) => a.printed != b.printed && b.printed is PrintDone,
      listener: (context, _) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.receiptSent))),
      builder: _page,
    ),
  );

  Widget _page(BuildContext context, ReceiptPrintState state) {
    final l10n = context.l10n;
    const gap = SizedBox(height: KSpacing.s8);
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: false),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsetsDirectional.all(KSpacing.s16),
          children: [
            if (!state.printerSet) ...[
              StatusBanner.notice(message: l10n.printerNotSet),
              gap,
            ],
            if (state.printed case PrintFailed(:final failure)) ...[
              StatusBanner(
                message: _failed(
                  state.secondCopyLeft
                      ? l10n.printedOneCopyOnly(printFailureText(l10n, failure))
                      : printFailureText(l10n, failure),
                ),
              ),
              gap,
            ],
            if (state.shareFailed) ...[
              StatusBanner(
                message: l10n.sharePdfFailed,
                onRetry: context.read<ReceiptPrintCubit>().share,
              ),
              gap,
            ],
            Center(
              child: ReceiptPaperWidget(child: PrintJobReceiptWidget(job: job)),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ReceiptActionsWidget(
        state: state,
        onDone: onDone,
        onNewInvoice: onNewInvoice,
      ),
    );
  }

  String _failed(String reason) => failedText?.call(reason) ?? reason;
}
