@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/auth_harness.dart';
import '../../../../helpers/daily_sales_fakes.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/test_app.dart';

/// Home in the shell for each role (the v14 example of today's sales):
/// light, dark and text scale 1.3. Then the other states of today's sales.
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
        final app = testScope(
          auth: AuthHarness(token: token),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          child: const App(),
        );
        sl.registerSingleton<DailySalesRepo>(
          ScriptedDailySalesRepo(
            Success(dailySalesExample(admin: role == 'admin')),
          ),
        );
        await tester.pumpWidget(app);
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

  for (final (state, result) in <(String, ApiResult<DailySalesModel>?)>[
    ('loading', null),
    ('empty', Success(noSales(admin: false))),
    ('error', const Failure(ApiError(ApiErrorType.server))),
    ('offline', const Failure(ApiError(ApiErrorType.network))),
  ]) {
    testWidgets('home sales $state light', (tester) async {
      tester.usePhoneScreen();
      final app = testScope(
        auth: AuthHarness(token: 'fake-token-1'),
        themeMode: ThemeMode.light,
        child: const App(),
      );
      sl.registerSingleton<DailySalesRepo>(
        ScriptedDailySalesRepo(result ?? Success(noSales(admin: false)))
          ..gate = result == null ? Completer<void>() : null,
      );
      await tester.pumpWidget(app);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await expectLater(
        find.byType(App),
        matchesGoldenFile('home_sales_${state}_light.png'),
      );
    });
  }

  for (final (name, scale) in [('light', 1.0), ('text130', 1.3)]) {
    testWidgets('the last seller above the navigation bar $name', (
      tester,
    ) async {
      tester.usePhoneScreen();
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = testScope(
        auth: AuthHarness(token: 'fake-token-2'),
        themeMode: ThemeMode.light,
        child: const App(),
      );
      sl.registerSingleton<DailySalesRepo>(
        ScriptedDailySalesRepo(Success(dailySalesExample(admin: true))),
      );
      await tester.pumpWidget(app);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(App),
        matchesGoldenFile('home_sellers_end_$name.png'),
      );
    });
  }
}
