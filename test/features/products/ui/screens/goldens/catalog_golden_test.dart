@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart'
    show adminToken, networkError, serverError, settle, workerToken;
import '../../../../../helpers/missing_prices.dart';
import '../../../../../helpers/server_names.dart';

/// The catalog for each role, light and dark, plus every state, the
/// filter sheet, pharmacy prices and text scale 1.3.
/// These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> golden(
    WidgetTester tester,
    String name, {
    String token = workerToken,
    bool dark = false,
    double textScale = 1,
    Currency currency = Currency.syp,
    bool empty = false,
    List<ProductModel>? seed,
    void Function(ScriptedCatalogRepo repo)? setup,
    Future<void> Function()? act,
  }) async {
    await pumpCatalogApp(
      tester,
      token: token,
      dark: dark,
      textScale: textScale,
      currency: currency,
      seed: empty ? const [] : seed,
      setup: setup,
    );
    await act?.call();
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byTooltip('الفلاتر'));
    await settle(tester);
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('catalog $role $theme', (tester) async {
        await golden(
          tester,
          'catalog_${role}_$theme',
          token: token,
          dark: dark,
        );
      });
    }
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('prices not set yet $theme', (tester) async {
      await golden(
        tester,
        'catalog_missing_prices_$theme',
        dark: dark,
        seed: [...missingPriceProducts, fakeCatalog.first],
      );
    });
  }

  testWidgets('products the app could not read', (tester) async {
    await golden(
      tester,
      'catalog_unreadable_light',
      setup: (repo) => repo.unreadable = 3,
    );
  });

  /// Lets the snackbar go.
  Future<void> waitForSnackBar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  }

  /// Puts the first two products on the invoice, two of the first.
  /// [under]: at a large text size the second card's "+" is under the
  /// invoice bar, so the list moves for the tap and back.
  Future<void> fillCart(WidgetTester tester, {bool under = false}) async {
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await settle(tester);
    }

    await tap(find.byType(AddButton).first);
    await tap(find.byTooltip('زيادة الكمية').first);
    // It covers the next card's "+" on this small screen.
    await waitForSnackBar(tester);
    final list = find.byType(ListView).last;
    if (under) await tester.drag(list, const Offset(0, -140));
    await settle(tester);
    await tap(find.byType(AddButton).first);
    if (under) await tester.drag(list, const Offset(0, 300));
    await settle(tester);
  }

  for (final (name, dark, scale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('text_scale_1_3', false, 1.3),
  ]) {
    testWidgets('products on the invoice $name', (tester) async {
      await golden(
        tester,
        'catalog_cart_$name',
        dark: dark,
        textScale: scale,
        act: () async {
          await fillCart(tester, under: scale > 1);
          await waitForSnackBar(tester);
        },
      );
    });
  }

  for (final (name, dark, scale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('text130', false, 1.3),
  ]) {
    testWidgets('the end of the list above the invoice bar $name', (
      tester,
    ) async {
      await golden(
        tester,
        'catalog_cart_end_$name',
        dark: dark,
        textScale: scale,
        seed: fakeCatalog.take(6).toList(),
        act: () async {
          await tester.tap(find.byType(AddButton).first);
          await settle(tester);
          await waitForSnackBar(tester);
          await tester.fling(
            find.byType(ListView).last,
            const Offset(0, -3000),
            4000,
          );
          await tester.pumpAndSettle();
        },
      );
    });
  }

  testWidgets('a product just joined the invoice', (tester) async {
    await golden(
      tester,
      'catalog_cart_added_light',
      act: () => fillCart(tester),
    );
  });

  testWidgets('the invoice cannot change offline', (tester) async {
    await golden(
      tester,
      'catalog_cart_offline_light',
      act: () async {
        await fillCart(tester);
        (sl<SaleDraftRepo>() as FakeSalesRepo).offline = true;
        await tester.tap(find.byTooltip('زيادة الكمية').first);
        await settle(tester);
        await waitForSnackBar(tester);
      },
    );
  });

  testWidgets('price names from the server', (tester) async {
    await golden(
      tester,
      'catalog_server_price_names_light',
      seed: [
        for (final p in fakeCatalog)
          serverNamed(p, first: 'عيادة', second: 'معهد'),
      ],
    );
  });

  testWidgets('catalog in USD', (tester) async {
    await golden(tester, 'catalog_usd_light', currency: Currency.usd);
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('filter sheet $theme', (tester) async {
      await golden(
        tester,
        'catalog_filter_sheet_$theme',
        dark: dark,
        act: () async {
          await openSheet(tester);
          await tester.tap(find.text('صيدلية').last);
          await settle(tester);
          await tester.tap(find.text('مضادات حيوية'));
          // Past the count's debounce, so the footer shows the real count.
          await settle(tester);
        },
      );
    });
  }

  testWidgets('filter sheet just opened: sticky footer with the count', (
    tester,
  ) async {
    await golden(
      tester,
      'catalog_filter_sheet_footer_light',
      act: () => openSheet(tester),
    );
  });

  testWidgets('filter sheet with nothing to show', (tester) async {
    await golden(
      tester,
      'catalog_filter_sheet_zero_dark',
      dark: true,
      act: () async {
        await tester.enterText(find.byType(TextField).last, 'فيلتك');
        await settle(tester);
        await openSheet(tester);
        await tester.tap(find.text('صيدلية').last);
        await settle(tester);
      },
    );
  });

  testWidgets('filtered with badge and chip', (tester) async {
    await golden(
      tester,
      'catalog_filtered_light',
      act: () async {
        await tester.tap(find.text('صيدلية'));
        await settle(tester);
      },
    );
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a subcategory in the second chips row $theme', (tester) async {
      await golden(
        tester,
        'catalog_subcategory_$theme',
        dark: dark,
        act: () async {
          await tester.tap(find.text('صيدلية'));
          await settle(tester);
          await tester.tap(find.text('مضادات حيوية'));
          await settle(tester);
        },
      );
    });
  }

  testWidgets('loading', (tester) async {
    final gate = Completer<void>();
    addTearDown(gate.complete);
    await golden(tester, 'catalog_loading_light', setup: (r) => r.gate = gate);
  });

  testWidgets('empty', (tester) async {
    await golden(tester, 'catalog_empty_light', empty: true);
  });

  testWidgets('no results', (tester) async {
    await golden(
      tester,
      'catalog_no_results_light',
      act: () async {
        await tester.enterText(find.byType(TextField).last, 'زرعات');
        await settle(tester);
      },
    );
  });

  testWidgets('error', (tester) async {
    await golden(
      tester,
      'catalog_error_light',
      setup: (r) => r.failure = serverError,
    );
  });

  testWidgets('offline', (tester) async {
    await golden(
      tester,
      'catalog_offline_dark',
      dark: true,
      setup: (r) => r.failure = networkError,
    );
  });

  testWidgets('offline from the device cache', (tester) async {
    await golden(
      tester,
      'catalog_cached_light',
      setup: (r) => r.cachedAt = DateTime(2026, 12, 9, 7, 30),
    );
  });

  testWidgets('pharmacy prices: pharmacist and public', (tester) async {
    await golden(
      tester,
      'catalog_pharmacy_light',
      act: () async {
        await tester.enterText(find.byType(TextField).last, 'MED');
        await settle(tester);
      },
    );
  });

  testWidgets('text scale 1.3', (tester) async {
    await golden(tester, 'catalog_light_text130', textScale: 1.3);
  });
}
