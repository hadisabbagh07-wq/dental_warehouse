import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/presentation/login/login_screen.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';
import '../../../helpers/test_app.dart';
import 'auth_test_scope.dart';

void main() {
  late AuthHarness h;
  setUp(() => h = AuthHarness());

  Future<void> pumpLogin(
    WidgetTester tester, {
    AppConfig? config,
    bool dark = false,
    double textScale = 1,
  }) async {
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(
        config: config,
        overrides: h.overrides,
        child: screenHost(
          const LoginScreen(),
          dark: dark,
          textScale: textScale,
        ),
      ),
    );
    await tester.pump();
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));

  Future<void> fillAndSubmit(
    WidgetTester tester,
    String email,
    String password,
  ) async {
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
    await tester.pump();
  }

  testWidgets('shows labels, the sign-in button and the admin hint', (
    tester,
  ) async {
    await pumpLogin(tester);
    expect(find.text('البريد الإلكتروني'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsNWidgets(2));
    expect(find.text('نسيت كلمة المرور؟ تواصل مع الإدارة'), findsOneWidget);
  });

  testWidgets('empty submit shows Arabic errors that clear on typing', (
    tester,
  ) async {
    await pumpLogin(tester);
    await fillAndSubmit(tester, '', '');
    expect(find.text('أدخل البريد الإلكتروني'), findsOneWidget);
    expect(find.text('أدخل كلمة المرور'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('login.email')),
        matching: find.byType(TextField),
      ),
      'a',
    );
    await tester.pump();
    expect(find.text('أدخل البريد الإلكتروني'), findsNothing);
    expect(find.text('أدخل كلمة المرور'), findsOneWidget);
  });

  testWidgets('format errors for email and a short password', (tester) async {
    await pumpLogin(tester);
    await fillAndSubmit(tester, 'worker', '1234');
    expect(
      find.text('أدخل بريدًا إلكترونيًا صحيحًا مثل name@example.com'),
      findsOneWidget,
    );
    expect(find.text('كلمة المرور 8 أحرف على الأقل'), findsOneWidget);
  });

  testWidgets('wrong credentials show the server message', (tester) async {
    await pumpLogin(tester);
    await fillAndSubmit(tester, DemoAccounts.workerEmail, 'WrongPass!');
    await tester.pump();
    expect(find.text(FakeAuthRepository.wrongCredentialsMessage), findsOne);
  });

  testWidgets('offline shows an inline alert', (tester) async {
    h.repo.offline = true;
    await pumpLogin(tester);
    await fillAndSubmit(
      tester,
      DemoAccounts.workerEmail,
      DemoAccounts.workerPassword,
    );
    await tester.pump();
    expect(
      find.text('لا يوجد اتصال بالإنترنت. تحقّق من الشبكة ثم حاول مرة أخرى.'),
      findsOneWidget,
    );
  });

  testWidgets('a valid sign-in updates the session', (tester) async {
    await pumpLogin(tester);
    await fillAndSubmit(
      tester,
      DemoAccounts.adminEmail,
      DemoAccounts.adminPassword,
    );
    await tester.pump();
    expect(
      container(tester).read(sessionControllerProvider).value?.email,
      DemoAccounts.adminEmail,
    );
  });

  testWidgets('the button shows a spinner while signing in', (tester) async {
    h = AuthHarness();
    final slow = FakeAuthRepository(
      tokens: h.tokens,
      latency: const Duration(milliseconds: 500),
    );
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(
        overrides: [...h.overrides.take(1), authRepositoryOverride(slow)],
        child: screenHost(const LoginScreen()),
      ),
    );
    await fillAndSubmit(
      tester,
      DemoAccounts.workerEmail,
      DemoAccounts.workerPassword,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // The session controller now restores with the same slow fake.
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('demo accounts fill the form, in fake dev builds only', (
    tester,
  ) async {
    await pumpLogin(tester);
    await tester.ensureVisible(find.text('تعبئة حساب المدير'));
    await tester.tap(find.text('تعبئة حساب المدير'));
    await tester.pump();
    expect(find.text(DemoAccounts.adminEmail), findsOneWidget);

    await pumpLogin(tester, config: fakeConfig(Flavor.prod));
    expect(find.text('تعبئة حساب المدير'), findsNothing);
    await pumpLogin(tester, config: AuthHarness.devConfig(fake: false));
    expect(find.text('تعبئة حساب المدير'), findsNothing);
  });

  testWidgets('accessible, and fits at text scale 1.3 in both themes', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpLogin(tester);
    await tester.expectAccessible();
    for (final dark in [false, true]) {
      await pumpLogin(tester, dark: dark, textScale: 1.3);
      await fillAndSubmit(tester, 'worker', '1');
      expect(tester.takeException(), isNull);
    }
    handle.dispose();
  });
}
