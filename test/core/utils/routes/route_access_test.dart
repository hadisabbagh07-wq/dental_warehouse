import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/utils/routes/nav_destinations.dart';
import 'package:dental_warehouse/core/utils/routes/route_access.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:flutter_test/flutter_test.dart';

AppUserModel userWith(Role role, [Set<Permission>? permissions]) =>
    AppUserModel(
      id: const UserId(1),
      name: 'x',
      email: 'x@demo.local',
      role: role,
      permissions: permissions ?? defaultPermissionsFor(role),
    );

final worker = SessionSignedIn(userWith(Role.worker));
final admin = SessionSignedIn(userWith(Role.admin));

String? go(String location, SessionView session) =>
    resolveRedirect(Uri.parse(location), session);

void main() {
  group('restoring or failed', () {
    test('goes to the splash, remembering the page', () {
      for (final s in [const SessionRestoring(), const SessionFailed()]) {
        expect(go('/', s), '/splash');
        expect(go('/customers', s), '/splash?from=%2Fcustomers');
        expect(go('/splash?from=/customers', s), isNull);
      }
    });
  });

  group('signed out', () {
    const out = SessionSignedOut();
    test('every page goes to login, remembering it', () {
      expect(go('/', out), '/login');
      expect(go('/invoices/new', out), '/login?from=%2Finvoices%2Fnew');
      expect(go('/login', out), isNull);
    });

    test('the page saved on the splash is carried to login', () {
      expect(go('/splash?from=/customers', out), '/login?from=%2Fcustomers');
    });
  });

  group('signed in', () {
    test('login and splash go home', () {
      expect(go('/login', worker), '/');
      expect(go('/splash', admin), '/');
    });

    test('login returns to the remembered page', () {
      expect(go('/login?from=/customers', worker), '/customers');
      expect(go('/splash?from=/products?q=x', admin), '/products?q=x');
    });

    test('a remembered page the user may not open goes home', () {
      expect(go('/login?from=/purchases/new', worker), '/');
    });

    test('never follows a remembered link to another host', () {
      expect(go('/login?from=//evil.example', worker), '/');
      expect(go('/login?from=https://evil.example', worker), '/');
      expect(go('/login?from=/login', worker), '/');
    });

    test('a worker deep-linking to an admin route goes home', () {
      expect(go('/purchases/new', worker), '/');
      expect(go('/purchases/new', admin), isNull);
    });

    test('everyone who may connect a printer opens its settings', () {
      final none = SessionSignedIn(userWith(Role.worker, {}));
      expect(go('/settings/printer', worker), isNull);
      expect(go('/settings/printer', none), '/');
      expect(go('/settings/printer', admin), isNull);
    });

    test('permission, not role, decides', () {
      final noCustomers = SessionSignedIn(
        userWith(Role.admin, {Permission.createSalesInvoice}),
      );
      expect(go('/customers', noCustomers), '/');
      expect(go('/customers/12', noCustomers), '/');
      expect(go('/customers', worker), isNull);
      expect(go('/invoices', noCustomers), isNull);
    });

    test('the dev gallery is never redirected', () {
      expect(go('/gallery', const SessionSignedOut()), isNull);
      expect(go('/gallery', const SessionRestoring()), isNull);
    });
  });

  test('permissionFor matches a route and the pages under it', () {
    expect(Routes.permissionFor('/customers'), Permission.manageCustomers);
    expect(Routes.permissionFor('/customers/3/edit'), Permission.editCustomer);
    expect(Routes.permissionFor('/customers/3'), Permission.manageCustomers);
    expect(Routes.permissionFor('/customersx'), isNull);
    expect(Routes.permissionFor('/invoices'), isNull);
    expect(
      Routes.permissionFor('/invoices/new'),
      Permission.createSalesInvoice,
    );
    expect(
      Routes.permissionFor('/invoices/drafts'),
      Permission.createSalesInvoice,
    );
  });

  test('a :param segment matches any one segment', () {
    expect(Routes.permissionFor('/invoices/7'), isNull);
    expect(Routes.permissionFor('/invoices/7/return'), Permission.createReturn);
    expect(Routes.permissionFor('/invoices/7/pay'), Permission.recordPayment);
    expect(
      Routes.permissionFor('/invoices/7/payment-receipt'),
      Permission.recordPayment,
    );
    expect(Routes.permissionFor('/invoices/7/receipt'), isNull);
    expect(Routes.permissionFor('/customers/3/account'), Permission.viewDebts);
    expect(Routes.permissionFor('/purchases/new'), Permission.managePurchases);
  });

  test('a worker deep-linking to an admin action goes home', () {
    for (final path in [
      '/invoices/7/return',
      '/invoices/7/pay',
      '/customers/3/edit',
      '/customers/3/account',
    ]) {
      expect(go(path, worker), '/', reason: path);
      expect(go(path, admin), isNull, reason: path);
    }
    expect(go('/invoices/7', worker), isNull);
    expect(go('/customers/3', worker), isNull);
  });

  test('both roles see the customers tab; it follows the permission', () {
    const all = NavDestination.values;
    expect(navDestinationsFor(userWith(Role.worker)), all);
    expect(navDestinationsFor(userWith(Role.admin)), all);
    expect(navDestinationsFor(userWith(Role.worker, {})), [
      NavDestination.home,
      NavDestination.products,
      NavDestination.invoices,
    ]);
  });
}
