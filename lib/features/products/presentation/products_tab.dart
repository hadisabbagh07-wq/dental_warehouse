import 'package:dental_warehouse/core/design_system/components/placeholder_page.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Products tab. The list, search and filters come in a later phase.
class ProductsTab extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PlaceholderPage(
      title: l10n.navProducts,
      icon: Icons.inventory_2_outlined,
      emptyTitle: l10n.productsEmptyTitle,
      emptyMessage: l10n.productsEmptyMessage,
    );
  }
}
