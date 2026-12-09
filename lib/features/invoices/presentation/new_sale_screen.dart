import 'package:dental_warehouse/core/design_system/components/placeholder_page.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Opened by the "+" action. The invoice flow comes in a later phase.
class NewSaleScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PlaceholderPage(
      title: l10n.newSaleInvoice,
      icon: Icons.point_of_sale_rounded,
      emptyTitle: l10n.newSaleComingTitle,
      emptyMessage: l10n.comingNextPhase,
      inShell: false,
    );
  }
}
