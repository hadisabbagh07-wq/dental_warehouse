@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/max_discount.dart';
import '../../../../../helpers/missing_prices.dart';
import '../../../../../helpers/open_sale.dart';
import '../../../../../helpers/sale_app.dart';

/// The sale on the server draft for each role, light and dark, plus every
/// state. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  /// Three lines for د. ليلى حداد (first price).
  Future<SaleApp> withLines(
    WidgetTester tester, {
    String token = workerToken,
    bool dark = false,
    double textScale = 1,
  }) async {
    final app = await pumpSaleApp(
      tester,
      token: token,
      dark: dark,
      textScale: textScale,
    );
    await seedSale(tester, items: [(1, 2), (2, 1), (11, 3)], customer: 2);
    return app;
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
  }

  Future<void> editFirstPrice(WidgetTester tester, String price) async {
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, price);
    await tester.tap(find.text('اعتماد السعر'));
    await settle(tester);
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('sale empty $role $theme', (tester) async {
        await pumpSaleApp(tester, token: token, dark: dark);
        await shoot(tester, 'sale_empty_${role}_$theme');
      });

      testWidgets('sale lines $role $theme', (tester) async {
        await withLines(tester, token: token, dark: dark);
        await shoot(tester, 'sale_lines_${role}_$theme');
      });
    }
  }

  // The seller left a sale unfinished: it is offered before a new one.
  for (final (name, dark, textScale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('light_text130', false, 1.3),
  ]) {
    testWidgets('sale: an open one is offered $name', (tester) async {
      await pumpSaleApp(
        tester,
        dark: dark,
        textScale: textScale,
        signedIn: (app) async => await leaveSaleOpen(app.sales),
      );
      await shoot(tester, 'sale_open_choice_$name');
    });
  }

  // Each line has its own switch, named by its category: labs, dental,
  // pharmacy and a category with no key. The dental line comes first and is
  // switched to "طالب".
  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('sale line price names $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark, extraProducts: priceNameProducts);
      await seedSale(
        tester,
        items: [(1, 1), (901, 1), (61, 1), (902, 1)],
        customer: 7,
      );
      await tester.tap(find.text('طالب'));
      await settle(tester);
      await shoot(tester, 'sale_line_price_names_$theme');
      if (!dark) {
        await scrollTo(tester, find.text('قفازات فحص (100 قطعة)'));
        await shoot(tester, 'sale_line_price_names_end_light');
      }
    });
  }

  // One price each: the other one says "غير محدد" and cannot be chosen.
  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('sale missing prices $theme', (tester) async {
      await pumpSaleApp(
        tester,
        dark: dark,
        extraProducts: missingPriceProducts,
      );
      await sl<SaleDraftCubit>().addProduct(secondMissing.id);
      await sl<SaleDraftCubit>().addProduct(
        firstMissing.id,
        tier: PriceTier.second,
      );
      await settle(tester);
      await scrollTo(tester, find.text('طبيب: غير محدد'));
      await shoot(tester, 'sale_missing_prices_$theme');
    });
  }

  testWidgets('sale: the server refuses a missing price', (tester) async {
    await pumpSaleApp(tester, extraProducts: missingPriceProducts);
    await sl<SaleDraftCubit>().addProduct(secondMissing.id);
    await sl<SaleDraftCubit>().addProduct(bothMissing.id);
    await settle(tester);
    await shoot(tester, 'sale_price_missing_light');
  });

  testWidgets('sale search: prices not set yet', (tester) async {
    await pumpSaleApp(tester, extraProducts: missingPriceProducts);
    await tester.enterText(find.byType(EditableText).first, 'MISS');
    await settle(tester);
    await shoot(tester, 'sale_search_missing_light');
  });

  testWidgets('sale total and equivalent', (tester) async {
    await withLines(tester);
    await scrollTo(tester, find.text('الإجمالي'));
    await shoot(tester, 'sale_total_light');
  });

  testWidgets('sale shown in USD', (tester) async {
    await withLines(tester);
    await tester.tap(find.text('دولار'));
    await settle(tester);
    await shoot(tester, 'sale_usd_light');
  });

  testWidgets('sale price editor', (tester) async {
    await withLines(tester, token: adminToken);
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await settle(tester);
    await shoot(tester, 'sale_price_edit_light');
  });

  testWidgets('sale admin price edit', (tester) async {
    await withLines(tester, token: adminToken, dark: true);
    await editFirstPrice(tester, '5600');
    await shoot(tester, 'sale_admin_override_dark');
  });

  testWidgets('sale price edit: 403 (if Laravel ever sends one)', (
    tester,
  ) async {
    final app = await withLines(tester, token: adminToken);
    app.sales.failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
    );
    await editFirstPrice(tester, '5600');
    await shoot(tester, 'sale_price_forbidden_light');
  });

  testWidgets('sale more than the stock', (tester) async {
    await withLines(tester);
    await saleCubit(tester).addProduct(2, quantity: 50);
    await settle(tester);
    await shoot(tester, 'sale_stock_error_light');
  });

  for (final (name, dark, scale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('text130', false, 1.3),
  ]) {
    testWidgets('nothing left of a product on the sale $name', (tester) async {
      final app = await pumpSaleApp(tester, dark: dark, textScale: scale);
      await seedSale(tester, items: [(1, app.sales.stockOf(1)), (2, 1)]);
      app.lookup.soldOut.add(1);
      await saleCubit(tester).addProduct(1);
      await settle(tester);
      await shoot(tester, 'sale_sold_out_$name');
    });
  }

  testWidgets('sale search results', (tester) async {
    await pumpSaleApp(tester);
    await tester.enterText(find.byType(EditableText).first, 'CMP-10');
    await settle(tester);
    await shoot(tester, 'sale_search_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('sale large discount warning (admin) $theme', (tester) async {
      await withLines(tester, token: adminToken, dark: dark);
      await editFirstPrice(tester, '4000');
      await shoot(tester, 'sale_large_discount_$theme');
    });
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('sale below the lowest price (admin) $theme', (tester) async {
      await pumpSaleApp(
        tester,
        token: adminToken,
        dark: dark,
        extraProducts: [maxDiscountProduct],
      );
      await sl<SaleDraftCubit>().addProduct(maxDiscountProduct.id);
      await settle(tester);
      await editFirstPrice(tester, '5000');
      await shoot(tester, 'sale_below_min_price_$theme');
    });
  }

  testWidgets('sale: the server refuses a price below the lowest', (
    tester,
  ) async {
    final app = await pumpSaleApp(
      tester,
      token: adminToken,
      extraProducts: [maxDiscountProduct],
    );
    await sl<SaleDraftCubit>().addProduct(maxDiscountProduct.id);
    await settle(tester);
    app.lookup.failure = const ApiError(ApiErrorType.network);
    await editFirstPrice(tester, '5000');
    await shoot(tester, 'sale_below_min_refused_light');
  });

  testWidgets('sale search results, not cached on the device', (tester) async {
    await pumpSaleApp(tester, cachedIds: {});
    await tester.enterText(find.byType(EditableText).first, 'CMP-10');
    await settle(tester);
    await shoot(tester, 'sale_search_uncached_light');
  });

  testWidgets('sale search results offline (cached catalog)', (tester) async {
    final app = await pumpSaleApp(tester);
    app.lookup.cachedAt = DateTime.utc(2026, 12, 8);
    await tester.enterText(find.byType(EditableText).first, 'CMP-10');
    await settle(tester);
    await shoot(tester, 'sale_search_offline_light');
  });

  testWidgets('sale search no results', (tester) async {
    await pumpSaleApp(tester);
    await tester.enterText(find.byType(EditableText).first, 'لا يوجد');
    await settle(tester);
    await shoot(tester, 'sale_search_empty_light');
  });

  testWidgets('sale new invoice asks first (admin)', (tester) async {
    await withLines(tester, token: adminToken, dark: true);
    await tester.tap(find.byTooltip('فاتورة جديدة'));
    await settle(tester);
    await shoot(tester, 'sale_discard_dialog_dark');
  });

  testWidgets('sale cancel dialog with a reason (worker)', (tester) async {
    await withLines(tester);
    await tester.tap(find.byTooltip('فاتورة جديدة'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, 'الزبون ما بدو');
    await shoot(tester, 'sale_discard_dialog_reason_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('sale expired $theme', (tester) async {
      final app = await withLines(tester, dark: dark);
      await app.sales.cancel(app.drafts.read(workerId.value)!);
      await tester.tap(find.byTooltip('زيادة الكمية').first);
      await settle(tester);
      await shoot(tester, 'sale_expired_$theme');
    });
  }

  testWidgets('sale offline: read-only', (tester) async {
    final app = await withLines(tester);
    app.sales.offline = true;
    await tester.tap(find.byTooltip('زيادة الكمية').first);
    await settle(tester);
    await shoot(tester, 'sale_offline_light');
  });

  testWidgets('sale offline: the draft could not open', (tester) async {
    await pumpSaleApp(
      tester,
      dark: true,
      setup: (app) => app.sales.offline = true,
    );
    await shoot(tester, 'sale_offline_dark');
  });

  testWidgets('sale open error', (tester) async {
    await pumpSaleApp(
      tester,
      setup: (app) => app.sales.failure = const ApiError(
        ApiErrorType.server,
        statusCode: 500,
      ),
    );
    await shoot(tester, 'sale_open_error_light');
  });

  testWidgets('sale at 1.3x text', (tester) async {
    await withLines(tester, textScale: 1.3);
    await shoot(tester, 'sale_lines_light_text130');
  });
}
