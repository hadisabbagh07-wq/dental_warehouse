@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../../helpers/photo_fakes.dart';

/// "صور المنتج" (admin): empty, five photos, deleting one, offline and at
/// 1.3x text. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<ScriptedCatalogRepo> open(
    WidgetTester tester, {
    int photos = 5,
    bool dark = false,
    double textScale = 1,
  }) async {
    final seed = <ProductModel>[
      withPhotos(fakeCatalog.first, numberedPhotos.take(photos).toList()),
    ];
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      seed: seed,
      dark: dark,
      textScale: textScale,
    );
    await tester.tap(
      find.widgetWithText(AppButton, photos == 0 ? 'إضافة صور' : 'تعديل الصور'),
    );
    await settle(tester);
    await tester.runAsync(() async {
      for (final photo in numberedPhotos.take(photos)) {
        await precacheImage(
          MemoryImage(photo.bytes),
          tester.element(find.byType(App)),
        );
      }
      for (final image in tester.widgetList<Image>(find.byType(Image))) {
        await precacheImage(image.image, tester.element(find.byType(App)));
      }
    });
    await settle(tester);
    return repo;
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('five photos $theme', (tester) async {
      await open(tester, dark: dark);
      await shoot(tester, 'product_photos_$theme');
    });
  }

  testWidgets('no photo yet', (tester) async {
    await open(tester, photos: 0);
    await shoot(tester, 'product_photos_empty_light');
  });

  testWidgets('delete one', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('خيارات الصورة 2'));
    await settle(tester);
    await tester.tap(find.text('حذف الصورة'));
    await settle(tester);
    await shoot(tester, 'product_photos_delete_light');
  });

  testWidgets('offline', (tester) async {
    final repo = await open(tester);
    repo.inner.offline = true;
    await tester.tap(find.byTooltip('خيارات الصورة 2'));
    await settle(tester);
    await tester.tap(find.text('اجعلها الرئيسية'));
    await settle(tester);
    await shoot(tester, 'product_photos_offline_light');
  });

  testWidgets('at 1.3x text', (tester) async {
    await open(tester, textScale: 1.3);
    await shoot(tester, 'product_photos_text_scale_1_3');
  });
}
