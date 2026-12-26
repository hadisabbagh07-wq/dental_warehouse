import 'package:dental_warehouse/core/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'customers_app.dart' show adminToken, appRouter, settle;
import 'pump_component.dart';
import 'test_app.dart';

/// The whole app signed in with [token] (an admin unless a
/// test says otherwise), on [location]. [setup] runs before
/// the screen loads.
Future<AuthHarness> pumpSettingsApp(
  WidgetTester tester, {
  String token = adminToken,
  String location = '/settings/printer',
  bool dark = false,
  double textScale = 1,
  Future<void> Function(AuthHarness harness)? setup,
}) async {
  tester.usePhoneScreen();
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final harness = AuthHarness(token: token);
  await setup?.call(harness);
  await tester.pumpWidget(
    testScope(
      auth: harness,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      child: const App(),
    ),
  );
  await settle(tester);
  appRouter(tester).go(location);
  await settle(tester);
  return harness;
}
