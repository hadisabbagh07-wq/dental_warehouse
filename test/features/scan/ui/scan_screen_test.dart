import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/catalog_app.dart';
import '../../../helpers/customers_app.dart' show settle;
import '../../../helpers/sale_app.dart';
import '../../../helpers/scan_fakes.dart';

/// Product 1 (40 in stock), product 3 and product 9 (no barcode: code
/// CMP-109) from the fake catalog.
const _p1 = '6291000000013';
const _p3 = '6291000000037';
const _unknown = '4006381333931';

FakeScannerViewFactory get _camera =>
    sl<ScannerViewFactory>() as FakeScannerViewFactory;
FakeCameraPermission get _permission =>
    sl<CameraPermissionService>() as FakeCameraPermission;

Future<void> _openScanner(WidgetTester tester) async {
  await tester.tap(find.byType(ScanButton));
  await settle(tester);
}

Future<void> _read(WidgetTester tester, String code) async {
  _camera.read(code);
  await settle(tester);
}

/// The open sale, while the scanner covers its screen.
SaleDraftReady get _openSale => sl<SaleDraftCubit>().state as SaleDraftReady;

SaleDraftReady _sale(WidgetTester tester) =>
    tester.element(find.byType(AppSearchField)).read<SaleDraftCubit>().state
        as SaleDraftReady;

void main() {
  group('from the sale', () {
    testWidgets(
      'each code is on the sale at once; the count shows; تم closes',
      (tester) async {
        await pumpSaleApp(tester);
        await _openScanner(tester);
        expect(find.text('لم يُضف شيء بعد'), findsOneWidget);

        await _read(tester, _p1);
        expect(find.textContaining('أُضيف: '), findsOneWidget);
        expect(find.text('أُضيف منتج واحد'), findsOneWidget);
        expect(_openSale.invoice.items.single.productId, 1);
        // The camera sees the same label many times a second: one read.
        await _read(tester, _p1);
        expect(find.text('أُضيف منتج واحد'), findsOneWidget);

        await _read(tester, _p3);
        expect(find.text('أُضيف منتجان'), findsOneWidget);

        await tester.tap(find.text('تم'));
        await settle(tester);
        final lines = _sale(tester).invoice.items;
        expect(lines.map((l) => l.productId), [1, 3]);
        expect(lines.map((l) => l.quantity), [1, 1]);
      },
    );

    testWidgets('تراجع takes the last scan off the sale', (tester) async {
      await pumpSaleApp(tester);
      await _openScanner(tester);
      await _read(tester, _p1);
      await _read(tester, _p3);
      await tester.tap(find.text('تراجع'));
      await settle(tester);
      expect(find.textContaining('أُزيل من الفاتورة: '), findsOneWidget);
      expect(find.text('أُضيف منتج واحد'), findsOneWidget);
      expect(find.text('تراجع'), findsNothing);
      expect(_openSale.invoice.items.single.productId, 1);
    });

    testWidgets('not sure: the seller picks one of the candidates', (
      tester,
    ) async {
      final app = await pumpSaleApp(tester);
      app.sales.unsureBarcodes[_unknown] = [1, 3];
      await _openScanner(tester);
      await _read(tester, _unknown);
      expect(find.text('اختر المنتج الصحيح'), findsOneWidget);
      expect(_openSale.invoice.items, isEmpty);
      await tester.tap(find.text(catalogProduct(3).name));
      await settle(tester);
      expect(find.text('اختر المنتج الصحيح'), findsNothing);
      expect(_openSale.invoice.items.single.productId, 3);
      expect(find.text('تراجع'), findsOneWidget);
    });

    testWidgets('the sale expired: the scanner closes and the sale says so', (
      tester,
    ) async {
      final app = await pumpSaleApp(tester);
      await _openScanner(tester);
      await app.sales.cancel(_openSale.invoice.id);
      await _read(tester, _p1);
      expect(find.text('مسح الباركود'), findsNothing);
      expect(find.text('انتهت صلاحية هذه الفاتورة'), findsOneWidget);
    });

    testWidgets('back keeps what was scanned', (tester) async {
      await pumpSaleApp(tester);
      await _openScanner(tester);
      await _read(tester, 'CMP-109');
      await tester.tap(find.byTooltip('إغلاق'));
      await settle(tester);
      expect(_sale(tester).invoice.items.single.productId, 9);
    });

    testWidgets('stops at the stock left after what is on the sale', (
      tester,
    ) async {
      await pumpSaleApp(tester);
      // Product 3 has little stock: put all of it on the sale first.
      final stock = catalogProduct(3).stockQuantity;
      final cubit = tester
          .element(find.byType(AppSearchField))
          .read<SaleDraftCubit>();
      await cubit.addProduct(3, quantity: stock);
      await settle(tester);
      await _openScanner(tester);
      await _read(tester, _p3);
      expect(find.textContaining('الكمية المتوفرة من'), findsOneWidget);
      expect(find.text('لم يُضف شيء بعد'), findsOneWidget);
    });

    testWidgets('unknown code: the sheet, then search by name', (tester) async {
      await pumpSaleApp(tester);
      await _openScanner(tester);
      await _read(tester, _p1);
      await _read(tester, _unknown);
      expect(find.text('لم نجد منتجاً بهذا الرمز'), findsOneWidget);
      expect(find.text(_unknown), findsOneWidget);
      // Reads are ignored while the sheet is open.
      await _read(tester, _p3);
      await tester.tap(find.text('بحث بالاسم'));
      await settle(tester);
      // Back on the sale with what was scanned, the search focused.
      expect(_sale(tester).invoice.items.single.productId, 1);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.focusNode?.hasFocus, isTrue);
    });

    testWidgets('unknown code: scan again resumes', (tester) async {
      await pumpSaleApp(tester);
      await _openScanner(tester);
      await _read(tester, _unknown);
      await tester.tap(find.text('مسح مرة أخرى'));
      await settle(tester);
      await _read(tester, _p3);
      expect(find.text('أُضيف منتج واحد'), findsOneWidget);
    });

    testWidgets('a misread says so and looks nothing up', (tester) async {
      final app = await pumpSaleApp(tester);
      await _openScanner(tester);
      app.lookup.failure = const ApiError(ApiErrorType.server);
      await _read(tester, '6291000000014');
      expect(
        find.text('لم يُقرأ الرمز بوضوح. قرّب الكاميرا وامسح مرة أخرى.'),
        findsOneWidget,
      );
    });

    testWidgets('offline: says so, retry adds once back', (tester) async {
      final app = await pumpSaleApp(tester);
      await _openScanner(tester);
      app.sales.offline = true;
      await _read(tester, _p1);
      expect(find.text('تعذّر البحث عن الرمز: لا يوجد اتصال.'), findsOneWidget);
      app.sales.offline = false;
      await tester.tap(find.text('إعادة المحاولة'));
      await settle(tester);
      expect(find.text('أُضيف منتج واحد'), findsOneWidget);
    });

    testWidgets('typing the code by hand', (tester) async {
      await pumpSaleApp(tester);
      await _openScanner(tester);
      await tester.tap(find.text('إدخال الرمز يدوياً'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'CMP-109');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('أُضيف منتج واحد'), findsOneWidget);
    });
  });

  group('from the catalog', () {
    testWidgets('a known code opens the product', (tester) async {
      await pumpCatalogApp(tester);
      await _openScanner(tester);
      await _read(tester, _p3);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
    });

    testWidgets('the panel has no count and no تم', (tester) async {
      await pumpCatalogApp(tester);
      await _openScanner(tester);
      expect(find.text('تم'), findsNothing);
      expect(find.text('لم يُضف شيء بعد'), findsNothing);
      expect(find.text('إدخال الرمز يدوياً'), findsOneWidget);
    });

    testWidgets('the torch button switches the flash', (tester) async {
      await pumpCatalogApp(tester);
      await _openScanner(tester);
      expect(_camera.torch, isFalse);
      await tester.tap(find.byTooltip('تشغيل الفلاش'));
      await settle(tester);
      expect(_camera.torch, isTrue);
      expect(find.byTooltip('إطفاء الفلاش'), findsOneWidget);
    });
  });

  group('camera permission', () {
    testWidgets('explained first; allowing starts the camera', (tester) async {
      await pumpCatalogApp(
        tester,
        setup: (_) => _permission.access = CameraAccess.askable,
      );
      await _openScanner(tester);
      expect(find.text('نحتاج الكاميرا'), findsOneWidget);
      expect(_permission.requests, 0, reason: 'no prompt before the tap');
      await tester.tap(find.text('السماح بالكاميرا'));
      await settle(tester);
      expect(_permission.requests, 1);
      expect(
        find.text('وجّه الكاميرا إلى الباركود أو ملصق المستودع'),
        findsOneWidget,
      );
    });

    testWidgets('refused: try again or search by name', (tester) async {
      await pumpCatalogApp(
        tester,
        setup: (_) => _permission
          ..access = CameraAccess.askable
          ..answer = CameraAccess.askable,
      );
      await _openScanner(tester);
      await tester.tap(find.text('السماح بالكاميرا'));
      await settle(tester);
      expect(find.text('لم يُسمح باستخدام الكاميرا'), findsOneWidget);
      await tester.tap(find.text('بحث بالاسم'));
      await settle(tester);
      expect(find.text('مسح الباركود'), findsNothing);
    });

    testWidgets('blocked: opens the settings', (tester) async {
      await pumpCatalogApp(
        tester,
        setup: (_) => _permission.access = CameraAccess.blocked,
      );
      await _openScanner(tester);
      expect(find.text('الكاميرا مغلقة لهذا التطبيق'), findsOneWidget);
      await tester.tap(find.text('فتح الإعدادات'));
      await settle(tester);
      expect(_permission.settingsOpened, 1);
    });
  });
}
