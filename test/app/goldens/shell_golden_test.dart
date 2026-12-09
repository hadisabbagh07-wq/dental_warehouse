@Tags(['golden'])
library;

import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_test_scope.dart';
import '../../helpers/pump_component.dart';
import '../../helpers/test_app.dart';

/// Home in the shell for each role: light, dark and text scale 1.3.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  for (final (role, token) in [
    ('worker', 'fake-token-1'),
    ('admin', 'fake-token-2'),
  ]) {
    for (final (variant, dark, scale) in [
      ('light', false, 1.0),
      ('dark', true, 1.0),
      ('light_text130', false, 1.3),
    ]) {
      testWidgets('home $role $variant', (tester) async {
        tester.usePhoneScreen();
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          testScope(
            overrides: [
              ...AuthHarness(token: token).overrides,
              themeModeStoreProvider.overrideWithValue(
                InMemoryThemeModeStore(dark ? ThemeMode.dark : ThemeMode.light),
              ),
            ],
            child: const App(),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(App),
          matchesGoldenFile('home_${role}_$variant.png'),
        );
      });
    }
  }
}
