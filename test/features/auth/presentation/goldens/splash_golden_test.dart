@Tags(['golden'])
library;

import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/presentation/splash/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/pump_component.dart';
import '../../../../helpers/test_app.dart';
import '../auth_test_scope.dart';

/// Splash while restoring, and when offline: light and dark.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  for (final (variant, dark) in [('light', false), ('dark', true)]) {
    testWidgets('splash restoring $variant', (tester) async {
      final h = AuthHarness(token: 'fake-token-1');
      tester.usePhoneScreen();
      await tester.pumpWidget(
        testScope(
          overrides: [
            ...h.overrides.take(1),
            authRepositoryOverride(
              FakeAuthRepository(
                tokens: h.tokens,
                latency: const Duration(seconds: 1),
              ),
            ),
          ],
          child: screenHost(const SplashScreen(), dark: dark),
        ),
      );
      await tester.pump();
      await expectLater(
        find.byType(SplashScreen),
        matchesGoldenFile('splash_restoring_$variant.png'),
      );
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('splash offline $variant', (tester) async {
      final h = AuthHarness(token: 'fake-token-1')..repo.offline = true;
      tester.usePhoneScreen();
      await tester.pumpWidget(
        testScope(
          overrides: h.overrides,
          child: screenHost(const SplashScreen(), dark: dark),
        ),
      );
      await tester.pump();
      await tester.pump();
      await expectLater(
        find.byType(SplashScreen),
        matchesGoldenFile('splash_offline_$variant.png'),
      );
    });
  }
}
