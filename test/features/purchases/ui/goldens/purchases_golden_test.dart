@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, pumpCustomersApp, settle;

/// "فواتير الشراء" (admin): the list (newest first, a cancelled one, no
/// amounts), a search that finds nothing, a server
/// without purchases, a purchase's details (lines with
/// quantity and stock now, the "costs are hidden" note), a cancelled
/// purchase, and the list and details at 1.3x text. These images are the
/// PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> open(
    WidgetTester tester,
    String location, {
    bool dark = false,
    double textScale = 1,
  }) => pumpCustomersApp(
    tester,
    token: adminToken,
    location: location,
    dark: dark,
    textScale: textScale,
  );

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('the list $theme', (tester) async {
      await open(tester, '/purchases', dark: dark);
      await shoot(tester, 'purchases_list_$theme');
    });

    testWidgets('a purchase $theme', (tester) async {
      await open(tester, '/purchases/1', dark: dark);
      await shoot(tester, 'purchase_details_$theme');
    });
  }

  testWidgets('a search that finds nothing', (tester) async {
    await open(tester, '/purchases');
    await tester.enterText(find.byType(TextField), 'zzz');
    await shoot(tester, 'purchases_no_results_light');
  });

  testWidgets('an old server without purchases (404)', (tester) async {
    await open(tester, '/');
    (sl<PurchasesRepo>() as FakePurchasesRepo).missing = true;
    appRouter(tester).go('/purchases');
    await shoot(tester, 'purchases_unavailable_light');
  });

  testWidgets('a cancelled purchase', (tester) async {
    await open(tester, '/purchases/2');
    await shoot(tester, 'purchase_details_cancelled_light');
  });

  testWidgets('the list and a purchase at 1.3x text', (tester) async {
    await open(tester, '/purchases', textScale: 1.3);
    await shoot(tester, 'purchases_list_light_text130');
    await open(tester, '/purchases/1', textScale: 1.3);
    await shoot(tester, 'purchase_details_light_text130');
  });
}
