import 'package:dental_warehouse/core/design_system/components/placeholder_page.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Purchase invoices (needs `createPurchaseInvoice`). Comes later.
class NewPurchaseScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PlaceholderPage(
      title: l10n.newPurchaseInvoice,
      icon: Icons.local_shipping_outlined,
      emptyTitle: l10n.newPurchaseComingTitle,
      emptyMessage: l10n.comingNextPhase,
      inShell: false,
    );
  }
}
