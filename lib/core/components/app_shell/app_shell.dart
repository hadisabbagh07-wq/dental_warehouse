import 'package:dental_warehouse/core/components/bottom_pill_nav.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/nav_destinations.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The signed-in frame: the current tab and the floating pill nav with
/// the "+" action. Tabs come from the user's permissions.
class AppShell extends StatelessWidget {
  const new({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = context.watch<SessionCubit>().state.user;
    final destinations = user == null
        ? const [NavDestination.home]
        : navDestinationsFor(user);
    final current = NavDestination.values[navigationShell.currentIndex];
    final selected = destinations.indexOf(current);

    PillNavItem itemFor(NavDestination d) => switch (d) {
      NavDestination.home => PillNavItem(
        icon: Icons.home_rounded,
        label: l10n.navHome,
      ),
      NavDestination.products => PillNavItem(
        icon: Icons.inventory_2_rounded,
        label: l10n.navProducts,
      ),
      NavDestination.invoices => PillNavItem(
        icon: Icons.receipt_long_rounded,
        label: l10n.navInvoices,
      ),
      NavDestination.customers => PillNavItem(
        icon: Icons.groups_rounded,
        label: l10n.navCustomers,
      ),
    };

    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: BottomPillNav(
        items: [for (final d in destinations) itemFor(d)],
        currentIndex: selected < 0 ? 0 : selected,
        onSelected: (i) {
          final branch = destinations[i].index;
          navigationShell.goBranch(
            branch,
            // Tapping the open tab again returns to its first page.
            initialLocation: branch == navigationShell.currentIndex,
          );
        },
        actionLabel: l10n.newSaleInvoice,
        onAction: user?.can(Permission.createSalesInvoice) ?? false
            ? () => context.pushNamed(Routes.newSaleName)
            : null,
      ),
    );
  }
}
