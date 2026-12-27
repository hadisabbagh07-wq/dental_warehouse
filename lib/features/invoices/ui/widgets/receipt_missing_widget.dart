import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A receipt link opened again without its receipt.
class ReceiptMissingWidget extends StatelessWidget {
  const new({required this.title, required this.onDone, super.key});

  final String title;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: false),
      body: SafeArea(
        top: false,
        child: CenteredScroll(
          child: EmptyState(
            icon: Icons.receipt_long_rounded,
            title: l10n.receiptMissingTitle,
            message: l10n.receiptMissingMessage,
            actionLabel: l10n.receiptDone,
            onAction: onDone,
          ),
        ),
      ),
    );
  }
}
