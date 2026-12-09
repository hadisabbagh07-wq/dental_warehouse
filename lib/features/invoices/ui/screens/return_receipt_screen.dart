import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_receipt_widget.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What travels to the return receipt as `extra`.
typedef ReturnReceiptData = ({
  SaleReturnModel saved,
  InvoiceDetailsModel details,
});

/// Shown right after a return is saved: the return receipt as it will
/// print (printing arrives in Phase 6, as for the sale receipt). "تم"
/// goes back to the invoice, already reloaded with the return.
class ReturnReceiptScreen extends StatelessWidget {
  const new({required this.data, super.key});

  /// Null when the page is reopened from a link without its data.
  final ReturnReceiptData? data;

  void _done(BuildContext context) =>
      context.canPop() ? context.pop() : context.goNamed(Routes.invoicesName);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = data;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.returnReceiptTitle),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        top: false,
        child: d == null
            ? CenteredScroll(
                child: EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: l10n.receiptMissingTitle,
                  message: l10n.returnReceiptMissingMessage,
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
                    child: ReturnReceiptWidget(
                      saved: d.saved,
                      details: d.details,
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: d == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  KSpacing.s16,
                  KSpacing.s8,
                  KSpacing.s16,
                  KSpacing.s12,
                ),
                child: AppButton(
                  label: l10n.receiptDone,
                  icon: Icons.check_rounded,
                  expand: true,
                  onPressed: () => _done(context),
                ),
              ),
            ),
    );
  }
}
