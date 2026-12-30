@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/fake_connection.dart';
import '../../../../../helpers/product_edit.dart';
import '../../../../../helpers/unit_products.dart';

/// Barcode and stock count on the product details (admin). These images are
/// the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> golden(
    WidgetTester tester,
    String name, {
    required Future<void> Function(ScriptedCatalogRepo repo) act,
    String token = adminToken,
    int id = 1,
    bool dark = false,
    double textScale = 1,
    List<ProductModel>? seed,
  }) async {
    final repo = await pumpCatalogApp(
      tester,
      token: token,
      location: '/products/$id',
      dark: dark,
      textScale: textScale,
      seed: seed,
    );
    await scrollToCodes(tester);
    await act(repo);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await settle(tester);
    await tester.tap(find.text(text).first);
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).last, text);
    await settle(tester);
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('stock and codes, admin $theme', (tester) async {
      await golden(
        tester,
        'product_edit_rows_$theme',
        dark: dark,
        act: (_) async {},
      );
    });

    testWidgets('a product with units, admin $theme', (tester) async {
      await golden(
        tester,
        'product_edit_units_$theme',
        dark: dark,
        seed: [unitProduct],
        act: (_) async {},
      );
    });

    testWidgets('barcode sheet $theme', (tester) async {
      await golden(
        tester,
        'barcode_sheet_edit_$theme',
        dark: dark,
        act: (_) => tap(tester, 'تعديل'),
      );
    });

    testWidgets('stock sheet $theme', (tester) async {
      await golden(
        tester,
        'stock_sheet_$theme',
        dark: dark,
        seed: [unitProduct],
        act: (_) async {
          await tap(tester, 'تعديل الكمية');
          await type(tester, '48');
          await tap(tester, 'جرد');
        },
      );
    });
  }

  testWidgets('a product with units, worker', (tester) async {
    await golden(
      tester,
      'product_units_worker_light',
      token: workerToken,
      seed: [unitProduct],
      act: (_) async {},
    );
  });

  testWidgets('offline', (tester) async {
    await golden(
      tester,
      'product_edit_offline_light',
      act: (_) async {
        (sl<ConnectionService>() as FakeConnection).set(connected: false);
        await settle(tester);
        await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
        await settle(tester);
      },
    );
  });

  testWidgets('offline, the buttons', (tester) async {
    await golden(
      tester,
      'product_edit_offline_end_light',
      act: (_) async {
        (sl<ConnectionService>() as FakeConnection).set(connected: false);
        await settle(tester);
        await scrollToCodes(tester);
      },
    );
  });

  testWidgets('barcode used by another product', (tester) async {
    await golden(
      tester,
      'barcode_sheet_used_light',
      id: 9,
      act: (_) async {
        await tap(tester, 'إضافة');
        await type(tester, fakeCatalog.first.barcode!);
        await tap(tester, 'حفظ الباركود');
      },
    );
  });

  testWidgets('delete the barcode', (tester) async {
    await golden(
      tester,
      'barcode_delete_light',
      act: (_) async {
        await tap(tester, 'تعديل');
        await tap(tester, 'حذف الباركود');
      },
    );
  });

  testWidgets('stock changed meanwhile', (tester) async {
    await golden(
      tester,
      'stock_sheet_changed_light',
      act: (repo) async {
        await tap(tester, 'تعديل الكمية');
        await type(tester, '37');
        await tap(tester, 'تالف');
        await repo.inner.adjustStock(1, difference: -2, note: 'x');
        await tap(tester, 'حفظ الكمية');
      },
    );
  });

  testWidgets('stock: below zero and no reason', (tester) async {
    await golden(
      tester,
      'stock_sheet_negative_light',
      act: (_) async {
        await tap(tester, 'تعديل الكمية');
        await type(tester, '-1');
      },
    );
  });

  testWidgets('stock: another reason, not written', (tester) async {
    await golden(
      tester,
      'stock_sheet_other_light',
      act: (_) async {
        await tap(tester, 'تعديل الكمية');
        await type(tester, '37');
        await tap(tester, 'أخرى');
        await tap(tester, 'حفظ الكمية');
      },
    );
  });

  testWidgets('text scale 1.3', (tester) async {
    await golden(
      tester,
      'product_edit_units_text130',
      textScale: 1.3,
      seed: [unitProduct],
      act: (_) async {},
    );
  });

  testWidgets('stock sheet, text scale 1.3', (tester) async {
    await golden(
      tester,
      'stock_sheet_text130',
      textScale: 1.3,
      seed: [unitProduct],
      act: (_) async {
        await scrollToStockEdit(tester);
        await tap(tester, 'تعديل الكمية');
        await type(tester, '37');
      },
    );
  });
}
