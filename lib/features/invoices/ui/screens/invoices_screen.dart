import 'package:dental_warehouse/core/components/placeholder_page.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Invoices tab. The invoice list comes with the invoice flow.
class InvoicesScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PlaceholderPage(
      title: l10n.navInvoices,
      icon: Icons.receipt_long_outlined,
      emptyTitle: l10n.invoicesEmptyTitle,
      emptyMessage: l10n.invoicesEmptyMessage,
    );
  }
}
