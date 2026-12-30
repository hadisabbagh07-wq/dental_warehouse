import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_form_screen.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_gallery_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photo_tile_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show appRouter, settle;
import '../../../../helpers/photo_fakes.dart';
import '../../../../helpers/product_form_app.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/scan_fakes.dart';

// Arabic copy the user sees (app_ar.arb).
const _add = 'إضافة منتج';
const _save = 'حفظ المنتج';
const _dental = 'مستلزمات طب الأسنان';
const _discardTitle = 'تجاهل التعديلات؟';
const _needCategory = 'اختر التصنيف أولاً لإدخال سعري البيع.';

void main() {
  testWidgets('a worker sees no "إضافة منتج"; a link to it goes home', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    expect(find.byTooltip(_add), findsNothing);
    appRouter(tester).go('/products/new');
    await settle(tester);
    expect(find.byType(ProductFormScreen), findsNothing);
  });

  testWidgets('saving empty shows what is missing; sale prices wait for a '
      'category', (tester) async {
    await openProductForm(tester);
    expect(find.text(_needCategory), findsOneWidget);
    await tapInForm(tester, find.widgetWithText(AppButton, _save));
    for (final error in ['أدخل السعر', 'اختر التصنيف', 'اكتب اسم المنتج.']) {
      await showInForm(tester, find.text(error), up: true);
      expect(find.text(error), findsOneWidget);
    }
    expect(find.byType(ProductFormScreen), findsOneWidget);
  });

  testWidgets('the sale prices are named by the category', (tester) async {
    await openProductForm(tester);
    await tapInForm(tester, find.text(_dental));
    expect(find.text(_needCategory), findsNothing);
    expect(formField('سعر الطبيب'), findsOneWidget);
    expect(formField('سعر الطالب'), findsOneWidget);
    await tapInForm(tester, find.text('صيدلية'));
    expect(formField('سعر الصيدلي'), findsOneWidget);
    expect(formField('سعر العموم'), findsOneWidget);
    expect(find.textContaining('السعر الأول'), findsNothing);
  });

  testWidgets('a saved product opens its page; the cost is never shown', (
    tester,
  ) async {
    final repo = await openProductForm(tester);
    await fillDentalProduct(tester);
    await tapInForm(tester, find.widgetWithText(AppButton, _save));
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    expect(find.text('كومبوزيت تجريبي A2'), findsWidgets);
    expect(find.text('1,330 ل.س'), findsWidgets);
    expect(find.textContaining('97,500'), findsNothing);
    final saved = (await repo.inner.byCode('NEW-001')).dataOrNull!;
    expect(saved.stockQuantity, 40);
    expect(saved.category.id, 1);
  });

  testWidgets("a used product code shows the server's message on its "
      'field', (tester) async {
    await openProductForm(tester);
    await fillDentalProduct(tester, code: fakeCatalog.first.productCode);
    await tapInForm(tester, find.widgetWithText(AppButton, _save));
    expect(find.byType(ProductFormScreen), findsOneWidget);
    expect(find.text('رمز المنتج مستخدم من قبل.'), findsOneWidget);
  });

  testWidgets('offline at save: the banner shows, the form stays', (
    tester,
  ) async {
    final repo = await openProductForm(tester);
    await fillDentalProduct(tester);
    repo.inner.offline = true;
    await tapInForm(tester, find.widgetWithText(AppButton, _save));
    expect(find.byType(StatusBanner), findsOneWidget);
    expect(find.byType(ProductFormScreen), findsOneWidget);
  });

  group('barcode', () {
    const label = 'الباركود (اختياري)';
    final scan = find.byTooltip('مسح الباركود بالكاميرا');
    FakeScannerViewFactory camera() =>
        sl<ScannerViewFactory>() as FakeScannerViewFactory;
    FakeCameraPermission permission() =>
        sl<CameraPermissionService>() as FakeCameraPermission;
    String typed(WidgetTester tester) =>
        tester.widget<AppTextField>(formField(label)).controller!.text;

    testWidgets('the camera fills the field, with a torch', (tester) async {
      await openProductForm(tester);
      await tapInForm(tester, scan);
      expect(find.text('وجّه الكاميرا إلى باركود المنتج'), findsOneWidget);
      expect(find.byTooltip('تشغيل الفلاش'), findsOneWidget);
      expect(find.text('لا يوجد رمز؟ صوّر المنتج'), findsNothing);
      camera().read('4006381333931');
      await settle(tester);
      expect(find.byType(ProductFormScreen), findsOneWidget);
      expect(typed(tester), '4006381333931');
    });

    testWidgets('closing the camera keeps what was typed', (tester) async {
      await openProductForm(tester);
      await enterInForm(tester, label, '123');
      await tapInForm(tester, scan);
      await tester.tap(find.byTooltip('إغلاق'));
      await settle(tester);
      expect(typed(tester), '123');
    });

    testWidgets('camera refused: why, and typing by hand', (tester) async {
      await openProductForm(tester);
      permission()
        ..access = CameraAccess.askable
        ..answer = CameraAccess.askable;
      await tapInForm(tester, scan);
      expect(find.textContaining('لقراءة باركود المنتج فقط'), findsOneWidget);
      expect(permission().requests, 0);
      await tester.tap(find.text('السماح بالكاميرا'));
      await settle(tester);
      expect(find.textContaining('أو كتابة الباركود يدوياً'), findsOneWidget);
      expect(find.text('بحث بالاسم'), findsNothing);
      await tester.tap(find.text('كتابة الباركود يدوياً'));
      await settle(tester);
      await enterInForm(tester, label, 'WH-77');
      expect(typed(tester), 'WH-77');
    });

    testWidgets('of another product: named on the field, which scrolls into '
        'view; not saved', (tester) async {
      final used = fakeCatalog.first;
      await openProductForm(tester, textScale: 1.3);
      await fillDentalProduct(tester);
      await enterInForm(tester, label, used.barcode!);
      await tapInForm(tester, find.widgetWithText(AppButton, _save));
      final message = 'هذا الباركود مستخدم للمنتج ${used.name}';
      final field = find.widgetWithText(AppTextField, message);
      expect(field.hitTestable(), findsOneWidget, reason: 'scrolled to it');
    });
  });

  group('box texts', () {
    final add = find.widgetWithText(AppButton, 'إضافة نص');
    Finder field(int n) => find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is AppTextField && w.label == 'نص $n',
      ),
      matching: find.byType(TextField),
    );

    Future<void> type(WidgetTester tester, int n, String text) async {
      await tapInForm(tester, add);
      await tester.enterText(field(n), text);
      await settle(tester);
    }

    testWidgets('up to five; one is removed; saved with the product', (
      tester,
    ) async {
      final repo = await openProductForm(tester);
      await fillDentalProduct(tester);
      for (final (i, text) in ['A1', 'B2', 'C3', 'D4', 'E5'].indexed) {
        await type(tester, i + 1, text);
      }
      expect(add, findsNothing);
      await tapInForm(tester, find.byTooltip('حذف النص 2'));
      expect(tester.widget<TextField>(field(2)).controller!.text, 'C3');
      expect(add, findsOneWidget);
      expect(
        tester.widget<TextField>(field(1)).textDirection,
        TextDirection.ltr,
      );
      await tapInForm(tester, find.widgetWithText(AppButton, _save));
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
      final saved = (await repo.inner.byCode('NEW-001')).dataOrNull!;
      expect(saved.recognitionTexts, ['A1', 'C3', 'D4', 'E5']);
    });

    testWidgets('a refused text says why, and stays typed', (tester) async {
      await openProductForm(tester);
      await fillDentalProduct(tester);
      await type(tester, 1, 'X');
      await tapInForm(tester, find.widgetWithText(AppButton, _save));
      expect(find.byType(ProductFormScreen), findsOneWidget);
      expect(find.textContaining('من 2 إلى 100'), findsOneWidget);
      expect(tester.widget<TextField>(field(1)).controller!.text, 'X');
    });

    testWidgets('a field takes 100 characters at most', (tester) async {
      await openProductForm(tester);
      await type(tester, 1, 'X' * 120);
      expect(tester.widget<TextField>(field(1)).controller!.text, 'X' * 100);
    });
  });

  group('photos', () {
    final add = find.widgetWithText(AppButton, 'إضافة صورة');
    final tiles = find.byType(ProductPhotoTileWidget);
    List<PickedPhoto> shown(WidgetTester tester) => [
      for (final t in tester.widgetList<ProductPhotoTileWidget>(tiles))
        numberedPhotos.firstWhere(
          (p) => p.bytes == (t.image! as MemoryImage).bytes,
        ),
    ];

    Future<void> choose(WidgetTester tester, List<PickedPhoto> chosen) async {
      (sl<PhotoPicker>() as FakePhotoPicker).next = PhotoPicked(chosen);
      await tapInForm(tester, add);
      await tester.tap(find.widgetWithText(AppButton, 'اختيار من الصور'));
      await settle(tester);
    }

    Future<void> menu(WidgetTester tester, int photo, String action) async {
      await tapInForm(tester, find.byTooltip('خيارات الصورة $photo'));
      await tester.tap(find.text(action));
      await settle(tester);
    }

    testWidgets('several at once; the first is the main one; remove', (
      tester,
    ) async {
      await openProductForm(tester);
      await tapInForm(tester, add);
      expect(find.text('التقاط صورة'), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await settle(tester);
      await choose(tester, numberedPhotos.take(3).toList());
      expect(shown(tester), numberedPhotos.take(3));
      expect(find.text('الرئيسية'), findsOneWidget);
      // At the end, where no field is cut by the edge of the screen.
      await showInForm(tester, find.widgetWithText(AppButton, _save));
      await tester.expectAccessible();
      await menu(tester, 1, 'حذف الصورة');
      expect(shown(tester), numberedPhotos.skip(1).take(2));
      await menu(tester, 2, 'حذف الصورة');
      await menu(tester, 1, 'حذف الصورة');
      expect(tiles, findsNothing);
      expect(add, findsOneWidget);
    });

    testWidgets('the menu and a long-press drag change the order', (
      tester,
    ) async {
      await openProductForm(tester);
      final [a, b, c, ...] = numberedPhotos;
      await choose(tester, [a, b, c]);
      await menu(tester, 3, 'اجعلها الرئيسية');
      expect(shown(tester), [c, a, b]);
      await menu(tester, 1, 'انقلها إلى الخلف');
      expect(shown(tester), [a, c, b]);
      await menu(tester, 3, 'انقلها إلى الأمام');
      expect(shown(tester), [a, b, c]);
      final drag = await tester.startGesture(tester.getCenter(tiles.at(0)));
      await tester.pump(const Duration(seconds: 1));
      await drag.moveTo(tester.getCenter(tiles.at(2)));
      await tester.pump();
      await drag.up();
      await settle(tester);
      expect(shown(tester), [b, c, a]);
    });

    testWidgets('six photos are the most', (tester) async {
      await openProductForm(tester);
      await choose(tester, numberedPhotos);
      expect(tiles, findsNWidgets(6));
      expect(add, findsNothing);
    });

    testWidgets('a product with photos opens with a gallery to swipe', (
      tester,
    ) async {
      await openProductForm(tester);
      await fillDentalProduct(tester);
      await choose(tester, numberedPhotos.take(3).toList());
      await tapInForm(tester, find.widgetWithText(AppButton, _save));
      expect(find.byType(ProductGalleryWidget), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
      // The page is right to left: the next photo comes from the left.
      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await settle(tester);
      expect(find.text('2/3'), findsOneWidget);
      await tester.expectAccessible();
    });
  });

  testWidgets('a refused camera says how to allow it', (tester) async {
    await openProductForm(tester);
    (sl<PhotoPicker>() as FakePhotoPicker).next = const PhotoPickDenied();
    await tapInForm(tester, find.widgetWithText(AppButton, 'إضافة صورة'));
    await tester.tap(find.widgetWithText(AppButton, 'التقاط صورة'));
    await settle(tester);
    await showInForm(
      tester,
      find.text('لا يمكن فتح الكاميرا أو الصور. اسمح بها من إعدادات الهاتف.'),
    );
    expect(
      find.text('لا يمكن فتح الكاميرا أو الصور. اسمح بها من إعدادات الهاتف.'),
      findsOneWidget,
    );
  });

  testWidgets('leaving with typed changes asks first', (tester) async {
    await openProductForm(tester);
    await enterInForm(tester, 'اسم المنتج', 'x');
    await Navigator.of(tester.element(find.byType(ProductFormScreen)))
        .maybePop();
    await settle(tester);
    expect(find.text(_discardTitle), findsOneWidget);
  });
}
