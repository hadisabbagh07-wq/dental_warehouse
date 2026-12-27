@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show settle;
import '../../../../helpers/product_form_app.dart';
import '../../../../helpers/sale_app.dart';
import '../../../../helpers/scan_fakes.dart';

/// The barcode scanner over a still "camera" (no camera runs in tests),
/// light and dark. The scanner is the same for Worker and Admin. These
/// images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  FakeScannerViewFactory camera() =>
      sl<ScannerViewFactory>() as FakeScannerViewFactory;
  FakeCameraPermission permission() =>
      sl<CameraPermissionService>() as FakeCameraPermission;

  Future<void> shot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> openScanner(WidgetTester tester) async {
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
  }

  Future<void> read(WidgetTester tester, String code) async {
    camera().read(code);
    await settle(tester);
  }

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('sale scanner, nothing yet $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      await openScanner(tester);
      await shot(tester, 'scan_sale_empty_$theme');
    });

    testWidgets('sale scanner, two added $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      await openScanner(tester);
      await read(tester, '6291000000037');
      await read(tester, '6291000000013');
      await shot(tester, 'scan_sale_added_$theme');
    });

    testWidgets('unknown code sheet $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      await openScanner(tester);
      await read(tester, '4006381333931');
      await shot(tester, 'scan_unknown_$theme');
    });

    testWidgets('catalog scanner $theme', (tester) async {
      await pumpCatalogApp(tester, dark: dark);
      await openScanner(tester);
      await shot(tester, 'scan_catalog_$theme');
    });

    testWidgets('camera explained first $theme', (tester) async {
      await pumpCatalogApp(
        tester,
        dark: dark,
        setup: (_) => permission().access = CameraAccess.askable,
      );
      await openScanner(tester);
      await shot(tester, 'scan_permission_explain_$theme');
    });
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('not sure: the candidates $theme', (tester) async {
      final app = await pumpSaleApp(tester, dark: dark);
      app.sales.unsureBarcodes['4006381333931'] = [1, 3];
      await openScanner(tester);
      await read(tester, '4006381333931');
      await shot(tester, 'scan_candidates_$theme');
    });

    testWidgets('from the barcode field $theme', (tester) async {
      await openProductForm(tester, dark: dark);
      await tapInForm(tester, find.byTooltip('مسح الباركود بالكاميرا'));
      await shot(tester, 'scan_barcode_field_$theme');
    });
  }

  testWidgets('camera explained, then refused, from the barcode field', (
    tester,
  ) async {
    await openProductForm(tester);
    permission()
      ..access = CameraAccess.askable
      ..answer = CameraAccess.askable;
    await tapInForm(tester, find.byTooltip('مسح الباركود بالكاميرا'));
    await shot(tester, 'scan_barcode_permission_explain');
    await tester.tap(find.text('السماح بالكاميرا'));
    await settle(tester);
    await shot(tester, 'scan_barcode_permission_denied');
  });

  testWidgets('no more stock', (tester) async {
    await pumpSaleApp(tester);
    // All of product 3 is already on the sale.
    final product = catalogProduct(3);
    await tester
        .element(find.byType(AppSearchField))
        .read<SaleDraftCubit>()
        .addProduct(product.id, quantity: product.stockQuantity);
    await settle(tester);
    await openScanner(tester);
    await read(tester, '6291000000037');
    await shot(tester, 'scan_stock_limit');
  });

  testWidgets('undone', (tester) async {
    await pumpSaleApp(tester);
    await openScanner(tester);
    await read(tester, '6291000000037');
    await tester.tap(find.text('تراجع'));
    await settle(tester);
    await shot(tester, 'scan_undone');
  });

  testWidgets('misread', (tester) async {
    await pumpSaleApp(tester);
    await openScanner(tester);
    await read(tester, '6291000000014');
    await shot(tester, 'scan_misread');
  });

  testWidgets('offline lookup', (tester) async {
    final app = await pumpSaleApp(tester);
    await openScanner(tester);
    app.sales.offline = true;
    await read(tester, '6291000000013');
    await shot(tester, 'scan_offline');
  });

  testWidgets('type the code', (tester) async {
    await pumpSaleApp(tester);
    await openScanner(tester);
    await tester.tap(find.text('إدخال الرمز يدوياً'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'CMP-109');
    await settle(tester);
    await shot(tester, 'scan_type_code');
  });

  testWidgets('camera refused', (tester) async {
    await pumpCatalogApp(
      tester,
      setup: (_) => permission()
        ..access = CameraAccess.askable
        ..answer = CameraAccess.askable,
    );
    await openScanner(tester);
    await tester.tap(find.text('السماح بالكاميرا'));
    await settle(tester);
    await shot(tester, 'scan_permission_denied');
  });

  testWidgets('camera blocked', (tester) async {
    await pumpCatalogApp(
      tester,
      setup: (_) => permission().access = CameraAccess.blocked,
    );
    await openScanner(tester);
    await shot(tester, 'scan_permission_blocked');
  });

  testWidgets('sale scanner at 1.3x text', (tester) async {
    await pumpSaleApp(tester, textScale: 1.3);
    await openScanner(tester);
    await read(tester, '6291000000037');
    await shot(tester, 'scan_sale_text_scale');
  });
}
