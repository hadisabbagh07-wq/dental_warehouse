import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_photos_screen.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_gallery_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photo_tile_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle;
import '../../../../helpers/photo_fakes.dart';
import '../../../../helpers/pump_component.dart';

void main() {
  final tiles = find.byType(ProductPhotoTileWidget);
  final add = find.widgetWithText(AppButton, 'إضافة صورة');

  Future<ScriptedCatalogRepo> open(
    WidgetTester tester, {
    int photos = 0,
  }) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      seed: photos == 0
          ? null
          : [
              withPhotos(
                fakeCatalog.first,
                numberedPhotos.take(photos).toList(),
              ),
            ],
    );
    await tester.tap(
      find.widgetWithText(AppButton, photos == 0 ? 'إضافة صور' : 'تعديل الصور'),
    );
    await settle(tester);
    expect(find.byType(ProductPhotosScreen), findsOneWidget);
    return repo;
  }

  Future<void> menu(WidgetTester tester, int photo, String action) async {
    await tester.tap(find.byTooltip('خيارات الصورة $photo'));
    await settle(tester);
    await tester.tap(find.text(action));
    await settle(tester);
  }

  testWidgets('a worker has no button; the link goes home', (tester) async {
    await pumpCatalogApp(tester, location: '/products/1');
    expect(find.text('إضافة صور'), findsNothing);
    appRouter(tester).go('/products/1/photos');
    await settle(tester);
    expect(find.byType(ProductPhotosScreen), findsNothing);
  });

  testWidgets('empty, add two from the phone; the details show them', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('لا توجد صور لهذا المنتج'), findsOneWidget);
    (sl<PhotoPicker>() as FakePhotoPicker).next = PhotoPicked(
      numberedPhotos.take(2).toList(),
    );
    await tester.tap(add);
    await settle(tester);
    await tester.tap(find.widgetWithText(AppButton, 'اختيار من الصور'));
    await settle(tester);
    expect(tiles, findsNWidgets(2));
    expect(find.text('2 من 6 صور'), findsOneWidget);
    await tester.expectAccessible();
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(ProductGalleryWidget), findsOneWidget);
    expect(find.text('تعديل الصور'), findsOneWidget);
  });

  testWidgets('make main, then delete after a confirmation', (tester) async {
    final repo = await open(tester, photos: 3);
    Future<List<int>> ids() async => [
      for (final i in (await repo.inner.product(1)).dataOrNull!.orderedImages)
        i.id,
    ];
    await menu(tester, 3, 'اجعلها الرئيسية');
    expect(await ids(), [3, 1, 2]);
    await menu(tester, 1, 'حذف الصورة');
    expect(find.text('حذف هذه الصورة؟'), findsOneWidget);
    expect(await ids(), hasLength(3));
    await tester.tap(find.widgetWithText(AppButton, 'حذف الصورة'));
    await settle(tester);
    expect(await ids(), [1, 2]);
    expect(tiles, findsNWidgets(2));
  });

  testWidgets('a full product offers no more; offline says so', (tester) async {
    final repo = await open(tester, photos: 6);
    expect(add, findsNothing);
    repo.inner.offline = true;
    await menu(tester, 2, 'انقلها إلى الخلف');
    expect(find.byType(StatusBanner), findsOneWidget);
    expect(tiles, findsNWidgets(6));
  });
}
