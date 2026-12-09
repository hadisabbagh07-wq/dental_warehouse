import 'package:dental_warehouse/app/navigation/app_routes.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';

/// The tabs of the bottom pill nav. Their order is the shell's branch
/// order, so do not reorder without updating the router.
enum NavDestination {
  home(AppRoutes.home),
  products(AppRoutes.products),
  invoices(AppRoutes.invoices),
  customers(AppRoutes.customers, Permission.manageCustomers);

  new(this.path, [this.requires]);

  final String path;
  final Permission? requires;
}

/// The tabs [user] sees, in order.
List<NavDestination> navDestinationsFor(AppUser user) => [
  for (final d in NavDestination.values)
    if (d.requires == null || user.can(d.requires!)) d,
];
