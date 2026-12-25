import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What a debt payment hands to its receipt: the server's payment and the
/// invoice read again after it (null when that read failed).
typedef DebtReceipt = ({PaymentModel payment, InvoiceModel? invoice});

/// Shown right after "تسديد دين": the payment receipt as it will print.
/// Printing arrives later, so "طباعة" is disabled for now. A reopened link
/// without the receipt shows an empty state.
class PaymentReceiptScreen extends StatelessWidget {
  const new({required this.receipt, super.key});

  final DebtReceipt? receipt;

  void _done(BuildContext context) =>
      context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = receipt;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.paymentReceiptTitle),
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
                  StatusBanner.notice(message: l10n.printComingSoon),
                  const SizedBox(height: KSpacing.s16),
                  Center(
                    child: ReceiptPaperWidget(
                      child: PaymentReceiptWidget(
                        payment: r.payment,
                        invoice: r.invoice,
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
                    AppButton(
                      label: l10n.printReceipt,
                      icon: Icons.print_outlined,
                      expand: true,
                      // The thermal printer arrives later.
                      onPressed: null,
                    ),
                    const SizedBox(height: KSpacing.s8),
                    AppButton(
                      label: l10n.receiptDone,
                      icon: Icons.check_rounded,
                      variant: AppButtonVariant.ghost,
                      expand: true,
                      onPressed: () => _done(context),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
