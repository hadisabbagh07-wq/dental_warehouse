@Tags(['golden'])
library;

import 'package:dental_warehouse/features/auth/presentation/login/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/pump_component.dart';
import '../../../../helpers/test_app.dart';
import '../auth_test_scope.dart';

/// Login screen at phone size: light, dark, text scale 1.3, and with
/// field errors. Generate on Linux only:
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
          overrides: AuthHarness().overrides,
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
}
