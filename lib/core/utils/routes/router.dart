import 'dart:async';

import 'package:dental_warehouse/core/components/app_shell/app_shell.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_state.dart';
import 'package:dental_warehouse/core/utils/routes/nav_destinations.dart';
import 'package:dental_warehouse/core/utils/routes/route_access.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/auth/ui/screens/login_screen.dart';
import 'package:dental_warehouse/features/auth/ui/screens/splash_screen.dart';
import 'package:dental_warehouse/features/customers/ui/screens/customer_details_screen.dart';
import 'package:dental_warehouse/features/customers/ui/screens/customer_form_screen.dart';
import 'package:dental_warehouse/features/customers/ui/screens/customers_screen.dart';
import 'package:dental_warehouse/features/home/ui/screens/home_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/customer_account_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/debt_payment_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/invoice_details_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/invoices_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/new_sale_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/open_drafts_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/payment_receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/payment_status_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/sale_return_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_form_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_photos_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_units_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/products_screen.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/new_purchase_screen.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/purchase_details_screen.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/purchases_screen.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/ui/screens/photo_recognition_screen.dart';
import 'package:dental_warehouse/features/scan/ui/screens/scan_screen.dart';
import 'package:dental_warehouse/features/settings/ui/screens/printer_settings_screen.dart';
import 'package:dental_warehouse/features/settings/ui/screens/settings_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Maps the session to what navigation needs.
SessionView sessionViewOf(SessionState session) => switch (session) {
  SessionRestoringState() => const SessionRestoring(),
  SessionFailureState() => const SessionFailed(),
  SessionSignedOutState() => const SessionSignedOut(),
  SessionSignedInState(:final user) => SessionSignedIn(user),
};

/// The app's [GoRouter], with the auth and permission redirect
/// (`resolveRedirect`) re-run on every `SessionCubit` change: sign in,
/// sign out, a 401, restore finished.
///
/// `devRoutes` come from `main_dev.dart` only and are registered only in
/// dev builds, so the gallery never ships in prod (tool/prod_import_audit.dart
/// checks that `main_prod.dart` does not even import it).
final class AppRouter {
  new({
    required AppConfig config,
    required SessionCubit session,
    List<RouteBase> devRoutes = const [],
  }) : _sessionChanged = _StreamListenable(session.stream) {
    router = GoRouter(
      initialLocation: Routes.home,
      refreshListenable: _sessionChanged,
      redirect: (context, state) =>
          resolveRedirect(state.uri, sessionViewOf(session.state)),
      routes: [
        GoRoute(
          path: Routes.splash,
          name: Routes.splashName,
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: Routes.login,
          name: Routes.loginName,
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: Routes.productNew,
          name: Routes.productNewName,
          builder: (context, state) => const ProductFormScreen(),
        ),
        GoRoute(
          path: Routes.productPhotos,
          name: Routes.productPhotosName,
          builder: (context, state) =>
              ProductPhotosScreen(id: _productId(state)),
        ),
        GoRoute(
          path: Routes.productUnits,
          name: Routes.productUnitsName,
          builder: (context, state) =>
              ProductUnitsScreen(id: _productId(state)),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(navigationShell: shell),
          // Branch order is NavDestination order.
          branches: [
            for (final d in NavDestination.values)
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: d.path,
                    name: d.name,
                    builder: (context, state) => _tab(context, d),
                    routes: [
                      // Product details stay in the Products tab, above the
                      // catalog, which keeps its scroll position and filters.
                      if (d == NavDestination.products)
                        GoRoute(
                          path: ':id',
                          name: Routes.productDetailsName,
                          builder: (context, state) =>
                              ProductDetailsScreen(id: _productId(state)),
                        ),
                    ],
                  ),
                ],
              ),
          ],
        ),
        // Customer pages open over the shell; the list keeps its place.
        // `new` comes before `:id` so it is never read as an id.
        GoRoute(
          path: Routes.customerNew,
          name: Routes.customerNewName,
          builder: (context, state) => const CustomerFormScreen(),
        ),
        GoRoute(
          path: Routes.customerDetails,
          name: Routes.customerDetailsName,
          builder: (context, state) =>
              CustomerDetailsScreen(id: _customerId(state)),
        ),
        GoRoute(
          path: Routes.customerEdit,
          name: Routes.customerEditName,
          builder: (context, state) =>
              CustomerFormScreen(id: _customerId(state)),
        ),
        GoRoute(
          path: Routes.customerAccount,
          name: Routes.customerAccountName,
          builder: (context, state) =>
              CustomerAccountScreen(id: _customerId(state)),
        ),
        GoRoute(
          path: Routes.settings,
          name: Routes.settingsName,
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: Routes.printerSettings,
          name: Routes.printerSettingsName,
          builder: (context, state) => const PrinterSettingsScreen(),
        ),
        GoRoute(
          path: Routes.newSale,
          name: Routes.newSaleName,
          builder: (context, state) => const NewSaleScreen(),
        ),
        GoRoute(
          path: Routes.openDrafts,
          name: Routes.openDraftsName,
          builder: (context, state) => const OpenDraftsScreen(),
        ),
        GoRoute(
          path: Routes.saleReceipt,
          name: Routes.saleReceiptName,
          builder: (context, state) => ReceiptScreen(
            receipt: switch (state.extra) {
              final SaleReceipt receipt => receipt,
              _ => null,
            },
          ),
        ),
        // After `newSale` and `saleReceipt`: `/invoices/new` stays the sale.
        GoRoute(
          path: Routes.invoiceDetails,
          name: Routes.invoiceDetailsName,
          builder: (context, state) =>
              InvoiceDetailsScreen(id: _invoiceId(state)),
        ),
        GoRoute(
          path: Routes.saleReturn,
          name: Routes.saleReturnName,
          builder: (context, state) => SaleReturnScreen(id: _invoiceId(state)),
        ),
        GoRoute(
          path: Routes.debtPayment,
          name: Routes.debtPaymentName,
          builder: (context, state) => DebtPaymentScreen(id: _invoiceId(state)),
        ),
        GoRoute(
          path: Routes.paymentStatus,
          name: Routes.paymentStatusName,
          builder: (context, state) =>
              PaymentStatusScreen(id: _invoiceId(state)),
        ),
        GoRoute(
          path: Routes.paymentReceipt,
          name: Routes.paymentReceiptName,
          builder: (context, state) => PaymentReceiptScreen(
            receipt: switch (state.extra) {
              final DebtReceipt receipt => receipt,
              _ => null,
            },
          ),
        ),
        GoRoute(
          path: Routes.scan,
          name: Routes.scanName,
          builder: (context, state) => ScanScreen(
            request: switch (state.extra) {
              final ScanRequestModel request => request,
              _ => const ScanRequestModel.catalog(),
            },
          ),
        ),
        GoRoute(
          path: Routes.scanPhoto,
          name: Routes.scanPhotoName,
          builder: (context, state) => PhotoRecognitionScreen(
            request: switch (state.extra) {
              final ScanRequestModel request => request,
              _ => const ScanRequestModel.catalog(),
            },
          ),
        ),
        GoRoute(
          path: Routes.purchases,
          name: Routes.purchasesName,
          builder: (context, state) => const PurchasesScreen(),
        ),
        GoRoute(
          path: Routes.newPurchase,
          name: Routes.newPurchaseName,
          builder: (context, state) => const NewPurchaseScreen(),
        ),
        GoRoute(
          path: Routes.purchaseDetails,
          name: Routes.purchaseDetailsName,
          builder: (context, state) =>
              PurchaseDetailsScreen(id: _purchaseId(state)),
        ),
        // Dev-only routes (the component gallery) never ship in prod builds.
        if (config.isDev) ...devRoutes,
      ],
    );
  }

  late final GoRouter router;
  final _StreamListenable _sessionChanged;

  /// A malformed id becomes 0, which the repo answers with "not found".
  static CustomerId _customerId(GoRouterState state) =>
      CustomerId(int.tryParse(state.pathParameters['id'] ?? '') ?? 0);

  /// A malformed id becomes 0, which the repo answers with "not found".
  static int _invoiceId(GoRouterState state) =>
      int.tryParse(state.pathParameters['id'] ?? '') ?? 0;

  /// A malformed id becomes 0, which the repo answers with "not found".
  static int _productId(GoRouterState state) =>
      int.tryParse(state.pathParameters['id'] ?? '') ?? 0;

  static int _purchaseId(GoRouterState state) => _productId(state);

  static Widget _tab(BuildContext context, NavDestination d) => switch (d) {
    NavDestination.home => const HomeScreen(),
    NavDestination.products => ProductsScreen(
      onOpen: (id) => context.goNamed(
        Routes.productDetailsName,
        pathParameters: {'id': '$id'},
      ),
    ),
    NavDestination.invoices => const InvoicesScreen(),
    NavDestination.customers => const CustomersScreen(),
  };

  void dispose() {
    router.dispose();
    _sessionChanged.dispose();
  }
}

/// Calls its listeners on every event of `stream` (go_router's
/// `refreshListenable`). A plain [Listenable], not a ChangeNotifier: state
/// lives in Cubits only (CLAUDE.md v2 section 2).
final class _StreamListenable implements Listenable {
  new(Stream<Object?> stream) {
    _subscription = stream.listen((_) {
      for (final listener in [..._listeners]) {
        listener();
      }
    });
  }

  late final StreamSubscription<Object?> _subscription;
  final List<VoidCallback> _listeners = [];

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void dispose() {
    unawaited(_subscription.cancel());
    _listeners.clear();
  }
}
