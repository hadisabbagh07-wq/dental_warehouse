@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart'
    show adminToken, networkError, serverError, settle, workerToken;
import '../../../../../helpers/missing_prices.dart';
import '../../../../../helpers/photo_fakes.dart';
import '../../../../../helpers/server_names.dart';

/// Product details for each role (Worker and Admin see the same prices,
/// no cost for anyone), dental and pharmacy, light and dark, plus every
/// state and text scale 1.3. These images are the PR screenshots.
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
    List<ProductModel>? seed,
    void Function(ScriptedCatalogRepo repo)? setup,
    Future<void> Function()? act,
  }) async {
    await pumpCatalogApp(
      tester,
      token: token,
      location: '/products/$id',
      dark: dark,
      textScale: textScale,
      currency: currency,
      seed: seed,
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

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a price not set yet $theme', (tester) async {
      await golden(
        tester,
        'details_missing_price_$theme',
        id: secondMissing.id,
        dark: dark,
        seed: missingPriceProducts,
      );
    });
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a product with several photos $theme', (tester) async {
      final photos = numberedPhotos.take(4).toList();
      await golden(
        tester,
        'product_details_gallery_$theme',
        dark: dark,
        seed: [withPhotos(fakeCatalog.first, photos)],
        act: () async {
          await tester.runAsync(() async {
            // Each provider holds its own copy of the bytes.
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await settle(tester);
        },
      );
    });
  }

  testWidgets('price names from the server', (tester) async {
    await golden(
      tester,
      'product_details_server_price_names_light',
      seed: [serverNamed(fakeCatalog.first, first: 'عيادة', second: 'معهد')],
    );
  });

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

  testWidgets('pharmacy product: pharmacist and public', (tester) async {
    await golden(tester, 'product_details_pharmacy_light', id: 63);
  });

  testWidgets('pharmacy product: stock, codes and description', (tester) async {
    await golden(
      tester,
      'product_details_pharmacy_end_dark',
      id: 63,
      dark: true,
      act: () => scrollToEnd(tester),
    );
  });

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

  testWidgets('text scale 1.3', (tester) async {
    await golden(
      tester,
      'product_details_admin_light_text130',
      token: adminToken,
      textScale: 1.3,
    );
  });
}
