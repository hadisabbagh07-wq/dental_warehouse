import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/auth/ui/screens/login_screen.dart';
import 'package:dental_warehouse/features/gallery/gallery_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/auth_harness.dart';
import '../helpers/pump_component.dart';
import '../helpers/test_app.dart';

const _workerToken = 'fake-token-1';
const _adminToken = 'fake-token-2';

late AuthHarness _h;

Future<void> _pumpApp(
  WidgetTester tester, {
  String? token,
  Flavor flavor = Flavor.dev,
  AuthHarness? harness,
}) async {
  _h = harness ?? AuthHarness(token: token);
  tester.usePhoneScreen();
  await tester.pumpWidget(
    testScope(
      config: fakeConfig(flavor),
      auth: _h,
      // Like main_dev.dart; prod gets the route too, to prove the router
      // still refuses it outside dev builds.
      child: App(devRoutes: [galleryRoute]),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

GoRouter _router(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Navigator).first));

String _location(WidgetTester tester) =>
    _router(tester).routerDelegate.currentConfiguration.uri.toString();

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('login.email')),
      matching: find.byType(TextField),
    ),
    email,
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('login.password')),
      matching: find.byType(TextField),
    ),
    password,
  );
  await tester.tap(find.byKey(const Key('login.submit')));
  await _settle(tester);
}

void main() {
  testWidgets('signed out: Arabic, right-to-left, on the login screen', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    final context = tester.element(find.byType(LoginScreen));
    expect(Localizations.localeOf(context), const Locale('ar'));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(_location(tester), '/login');
  });

  testWidgets('a worker signs in and gets the shell with every tab', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _settle(tester);
    await _signIn(
      tester,
      DemoAccounts.workerEmail,
      DemoAccounts.workerPassword,
    );

    expect(_location(tester), '/');
    expect(find.text('مرحبًا، سامر الخطيب'), findsOneWidget);
    expect(find.text('عامل'), findsOneWidget);
    for (final icon in [
      Icons.home_rounded,
      Icons.inventory_2_rounded,
      Icons.receipt_long_rounded,
      Icons.groups_rounded,
    ]) {
      expect(find.byIcon(icon), findsOneWidget);
    }
    // Workers sell but do not buy from suppliers.
    expect(find.text('فاتورة مبيع جديدة'), findsWidgets);
    expect(find.text('فواتير الشراء'), findsNothing);
  });

  testWidgets('an admin sees the purchase action', (tester) async {
    await _pumpApp(tester, token: _adminToken);
    await _settle(tester);
    expect(find.text('مدير'), findsOneWidget);
    expect(find.text('فواتير الشراء'), findsOneWidget);
    await tester.tap(find.text('فواتير الشراء'));
    await _settle(tester);
    expect(find.text('فاتورة شراء جديدة'), findsOneWidget);
    await tester.tap(find.text('فاتورة شراء جديدة'));
    await _settle(tester);
    expect(find.text('اسم المورّد'), findsOneWidget);
  });

  testWidgets('a worker deep-linking to an admin route lands home', (
    tester,
  ) async {
    await _pumpApp(tester, token: _workerToken);
    await _settle(tester);
    _router(tester).go('/purchases/new');
    await _settle(tester);
    expect(_location(tester), '/');
    expect(find.text('اسم المورّد'), findsNothing);

    unawaited(_router(tester).push<void>('/purchases/new'));
    await _settle(tester);
    expect(find.text('اسم المورّد'), findsNothing);
  });

  testWidgets('the shell is accessible and fits at text scale 1.3', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, token: _adminToken);
    await _settle(tester);
    await tester.expectAccessible();
    handle.dispose();
  });

  testWidgets('the page asked for before login opens after it', (tester) async {
    await _pumpApp(tester);
    await _settle(tester);
    _router(tester).go('/customers');
    await _settle(tester);
    expect(_location(tester), '/login?from=%2Fcustomers');

    await _signIn(
      tester,
      DemoAccounts.workerEmail,
      DemoAccounts.workerPassword,
    );
    expect(_location(tester), '/customers');
    expect(find.text('د. ليلى حداد'), findsOneWidget);
  });

  testWidgets('tabs switch, and "+" opens a new sales invoice', (tester) async {
    await _pumpApp(tester, token: _workerToken);
    await _settle(tester);

    await tester.tap(find.byIcon(Icons.inventory_2_rounded));
    await _settle(tester);
    expect(_location(tester), '/products');
    expect(find.text('كومبوزيت ضوئي فيلتك Z350 XT لون A2'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.receipt_long_rounded));
    await _settle(tester);
    expect(_location(tester), '/invoices');
    expect(find.text('INV-202612-00502'), findsOneWidget, reason: 'own sales');

    await tester.tap(find.byTooltip('فاتورة مبيع جديدة'));
    await _settle(tester);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  testWidgets('settings signs out back to the login screen', (tester) async {
    await _pumpApp(tester, token: _adminToken);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('home.settings')));
    await _settle(tester);
    expect(find.text('admin@demo.local'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings.signOut')));
    await _settle(tester);
    expect(_location(tester), '/login');
    expect(await _h.tokens.read(), isNull);
  });

  testWidgets('a 401 from the server sends the user to login', (tester) async {
    await _pumpApp(tester, token: _workerToken);
    await _settle(tester);
    expect(_location(tester), '/');

    _h.expiry.notify(SessionEnd.expired);
    await _settle(tester);
    expect(_location(tester), '/login');
  });

  testWidgets('a stopped account goes to login, which says so', (tester) async {
    await _pumpApp(tester, token: _workerToken);
    await _settle(tester);

    _h.expiry.notify(SessionEnd.accountDisabled);
    await _settle(tester);
    expect(_location(tester), '/login');
    expect(find.text('تم إيقاف هذا الحساب'), findsOneWidget);
    expect(await _h.tokens.read(), isNull);
  });

  testWidgets('a stopped account at start-up: login says so', (tester) async {
    final harness = AuthHarness(token: _workerToken)
      ..repo.disabled.add('worker@demo.local');
    await _pumpApp(tester, harness: harness);
    await _settle(tester);
    expect(_location(tester), '/login');
    expect(find.text('تم إيقاف هذا الحساب'), findsOneWidget);
  });

  testWidgets('offline at start-up: splash error, retry goes home', (
    tester,
  ) async {
    final harness = AuthHarness(token: _workerToken)..repo.offline = true;
    await _pumpApp(tester, harness: harness);
    await _settle(tester);
    expect(find.byType(ErrorState), findsOneWidget);
    expect(_location(tester), startsWith('/splash'));

    harness.repo.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await _settle(tester);
    expect(_location(tester), '/');
  });

  testWidgets('tabs follow permissions, not roles', (tester) async {
    final limited = AuthHarness(token: 'fake-token-9');
    final repo = FakeAuthRepo(
      tokens: limited.tokens,
      latency: Duration.zero,
      accounts: [
        ...DemoAccounts.all,
        const FakeAccount(
          password: 'Limited123!',
          user: AppUserModel(
            id: UserId(9),
            name: 'محدود',
            email: 'limited@demo.local',
            role: Role.worker,
            permissions: {Permission.createSalesInvoice},
          ),
        ),
      ],
    );
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(auth: limited.withRepo(repo), child: const App()),
    );
    await _settle(tester);
    expect(find.byIcon(Icons.groups_rounded), findsNothing);
    expect(find.byIcon(Icons.inventory_2_rounded), findsOneWidget);
  });

  testWidgets('dev settings open the gallery; prod has no gallery', (
    tester,
  ) async {
    await _pumpApp(tester, token: _workerToken);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('home.settings')));
    await _settle(tester);
    await tester.ensureVisible(find.text('عرض مكتبة المكوّنات'));
    await tester.tap(find.text('عرض مكتبة المكوّنات'));
    // The gallery shows live spinners, so it never settles; pump instead.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('مكتبة المكوّنات'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pumpApp(tester, token: _workerToken, flavor: Flavor.prod);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('home.settings')));
    await _settle(tester);
    expect(find.text('عرض مكتبة المكوّنات'), findsNothing);
    _router(tester).go('/gallery');
    await _settle(tester);
    expect(find.text('مكتبة المكوّنات'), findsNothing);
  });
}
