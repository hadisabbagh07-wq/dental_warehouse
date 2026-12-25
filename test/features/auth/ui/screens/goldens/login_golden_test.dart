@Tags(['golden'])
library;

import 'package:dental_warehouse/features/auth/ui/screens/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/auth_harness.dart';
import '../../../../../helpers/pump_component.dart';
import '../../../../../helpers/test_app.dart';

/// Login screen at phone size: light, dark, text scale 1.3, and with
/// field errors; and after the dashboard stopped the account. Generate on
/// Linux only:
/// flutter test --update-goldens --tags golden
void main() {
  for (final (variant, dark, scale, withErrors) in [
    ('light', false, 1.0, false),
    ('dark', true, 1.0, false),
    ('light_text130', false, 1.3, false),
    ('light_errors', false, 1.0, true),
  ]) {
    testWidgets('login $variant', (tester) async {
      tester.usePhoneScreen();
      await tester.pumpWidget(
        testScope(
          auth: AuthHarness(),
          child: screenHost(const LoginScreen(), dark: dark, textScale: scale),
        ),
      );
      if (withErrors) {
        await tester.enterText(
          find.descendant(
            of: find.byKey(const Key('login.email')),
            matching: find.byType(TextField),
          ),
          'worker@',
        );
        await tester.tap(find.byKey(const Key('login.submit')));
      }
      await tester.pump();
      // Let the field border finish its colour animation.
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(
        find.byType(LoginScreen),
        matchesGoldenFile('login_$variant.png'),
      );
    });
  }

  testWidgets('login account_disabled_light', (tester) async {
    tester.usePhoneScreen();
    final auth = AuthHarness(token: 'fake-token-1')
      ..repo.disabled.add('worker@demo.local');
    await tester.pumpWidget(
      testScope(auth: auth, child: const SizedBox.shrink()),
    );
    // The restore runs after the first frame and ends the session.
    await tester.pump();
    await tester.pumpWidget(screenHost(const LoginScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(LoginScreen),
      matchesGoldenFile('login_account_disabled_light.png'),
    );
  });
}
