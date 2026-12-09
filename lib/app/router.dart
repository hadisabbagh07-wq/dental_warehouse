import 'dart:async';

import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/navigation/app_routes.dart';
import 'package:dental_warehouse/app/navigation/nav_destinations.dart';
import 'package:dental_warehouse/app/navigation/route_access.dart';
import 'package:dental_warehouse/app/shell/app_shell.dart';
import 'package:dental_warehouse/app/shell/home_tab.dart';
import 'package:dental_warehouse/core/logic/singleton/statics.dart';
import 'package:dental_warehouse/core/services/session/session_state.dart';
import 'package:dental_warehouse/features/auth/ui/screens/login_screen.dart';
import 'package:dental_warehouse/features/auth/ui/screens/splash_screen.dart';
import 'package:dental_warehouse/features/customers/ui/screens/customers_screen.dart';
import 'package:dental_warehouse/features/invoices/presentation/invoices_tab.dart';
import 'package:dental_warehouse/features/invoices/presentation/new_sale_screen.dart';
import 'package:dental_warehouse/features/products/presentation/products_tab.dart';
import 'package:dental_warehouse/features/purchases/presentation/new_purchase_screen.dart';
import 'package:dental_warehouse/features/settings/presentation/settings_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// Maps the session to what navigation needs.
SessionView sessionViewOf(SessionState session) => switch (session) {
  SessionRestoringState() => const SessionRestoring(),
  SessionFailureState() => const SessionFailed(),
  SessionSignedOutState() => const SessionSignedOut(),
  SessionSignedInState(:final user) => SessionSignedIn(user),
};

/// Routes that only dev builds register. `main_dev.dart` passes the gallery
/// route here, so the gallery's code is not even imported by `main_prod.dart`
/// (tool/prod_import_audit.dart checks the import graph).
@Riverpod(keepAlive: true)
List<RouteBase> devRoutes(Ref ref) => const [];

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final config = ref.watch(appConfigProvider);

  // Re-run the redirect whenever the session changes (sign in, sign out,
  // a 401, restore finished). Temporary adapter from the SessionCubit to
  // this Riverpod-built router; PR 14 moves the router off Riverpod.
  final session = Statics.session;
  final sessionChanged = ValueNotifier(0);
  final subscription = session.stream.listen((_) => sessionChanged.value++);
  ref.onDispose(() {
    unawaited(subscription.cancel());
    sessionChanged.dispose();
  });

  Widget tab(NavDestination d) => switch (d) {
    NavDestination.home => const HomeTab(),
    NavDestination.products => const ProductsTab(),
    NavDestination.invoices => const InvoicesTab(),
    NavDestination.customers => const CustomersScreen(),
  };

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: sessionChanged,
    redirect: (context, state) =>
        resolveRedirect(state.uri, sessionViewOf(session.state)),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        // Branch order is NavDestination order.
        branches: [
          for (final d in NavDestination.values)
            StatefulShellBranch(
              routes: [
                GoRoute(path: d.path, builder: (context, state) => tab(d)),
              ],
            ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.newSale,
        builder: (context, state) => const NewSaleScreen(),
      ),
      GoRoute(
        path: AppRoutes.newPurchase,
        builder: (context, state) => const NewPurchaseScreen(),
      ),
      // Dev-only routes (the component gallery) never ship in prod builds.
      if (config.isDev) ...ref.watch(devRoutesProvider),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
