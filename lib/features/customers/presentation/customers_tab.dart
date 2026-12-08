import 'package:dental_warehouse/core/design_system/components/placeholder_page.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Customers tab (needs `manageCustomers`). The list, search, add and
/// edit screens are the first slice of Phase 3.
class CustomersTab extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PlaceholderPage(
      title: l10n.navCustomers,
      icon: Icons.groups_outlined,
      emptyTitle: l10n.customersEmptyTitle,
      emptyMessage: l10n.customersEmptyMessage,
    );
  }
}
