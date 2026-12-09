@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart'
    show adminToken, networkError, serverError, settle, workerToken;

/// Product details for each role (the Worker-vs-Admin pair proves the cost
/// card is Admin-only), light and dark, plus every state and text scale
/// 1.3. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> golden(
    WidgetTester tester,
    String name, {
    String token = workerToken,
    int id = 1,
    bool dark = false,
    double textScale = 1,
    Currency currency = Currency.syp,
    bool rateOffline = false,
    void Function(ScriptedProductsRepo repo)? setup,
    Future<void> Function()? act,
  }) async {
    await pumpCatalogApp(
      tester,
      token: token,
      location: '/products/$id',
      dark: dark,
      textScale: textScale,
      currency: currency,
      rateOffline: rateOffline,
      setup: setup,
    );
    await act?.call();
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await settle(tester);
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('details $role $theme', (tester) async {
        await golden(
          tester,
          'product_details_${role}_$theme',
          token: token,
          dark: dark,
        );
      });
    }
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('Admin with the cost shown $theme', (tester) async {
      await golden(
        tester,
        'product_details_admin_cost_shown_$theme',
        token: adminToken,
        dark: dark,
        act: () async {
          await tester.tap(find.byTooltip('إظهار سعر التكلفة'));
          await settle(tester);
        },
      );
    });
  }

  testWidgets('Admin in USD', (tester) async {
    await golden(
      tester,
      'product_details_admin_usd_light',
      token: adminToken,
      currency: Currency.usd,
    );
  });

  testWidgets('stock and codes', (tester) async {
    await golden(
      tester,
      'product_details_codes_light',
      act: () => scrollToEnd(tester),
    );
  });

  testWidgets('low stock, no barcode', (tester) async {
    // Product 14: low stock and no manufacturer barcode.
    await golden(
      tester,
      'product_details_low_no_barcode_dark',
      id: 14,
      dark: true,
      act: () => scrollToEnd(tester),
    );
  });

  testWidgets('loading', (tester) async {
    final gate = Completer<void>();
    addTearDown(gate.complete);
    await golden(
      tester,
      'product_details_loading_light',
      setup: (r) => r.gate = gate,
    );
  });

  testWidgets('not found', (tester) async {
    await golden(tester, 'product_details_not_found_light', id: 9999);
  });

  testWidgets('error', (tester) async {
    await golden(
      tester,
      'product_details_error_light',
      setup: (r) => r.failure = serverError,
    );
  });

  testWidgets('offline', (tester) async {
    await golden(
      tester,
      'product_details_offline_dark',
      dark: true,
      setup: (r) => r.failure = networkError,
    );
  });

  testWidgets('no exchange rate: USD with a note', (tester) async {
    await golden(
      tester,
      'product_details_no_rate_light',
      token: adminToken,
      rateOffline: true,
    );
  });

  testWidgets('text scale 1.3', (tester) async {
    await golden(
      tester,
      'product_details_admin_light_text130',
      token: adminToken,
      textScale: 1.3,
    );
  });
}
