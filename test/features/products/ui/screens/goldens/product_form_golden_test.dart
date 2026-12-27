@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart' show settle;
import '../../../../../helpers/photo_fakes.dart';
import '../../../../../helpers/product_form_app.dart';

/// "إضافة منتج" (admin): the empty form (sale prices wait for a
/// category), a dental product filled in (prices named "سعر الطبيب" /
/// "سعر الطالب", the cost note), what is missing on save, the server's
/// message on a used product code, and the form at 1.3x text. These
/// images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  final save = find.widgetWithText(AppButton, 'حفظ المنتج');
  final subcategory = find.text('التصنيف الفرعي (اختياري)');

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('empty $theme', (tester) async {
      await openProductForm(tester, dark: dark);
      await shoot(tester, 'product_form_empty_$theme');
    });

    testWidgets('a dental product filled in $theme', (tester) async {
      await openProductForm(tester, dark: dark);
      await fillDentalProduct(tester);
      await showInForm(tester, subcategory, up: true);
      await tester.ensureVisible(subcategory);
      await shoot(tester, 'product_form_dental_$theme');
    });
  }

  testWidgets('what is missing on save', (tester) async {
    await openProductForm(tester);
    await tapInForm(tester, save);
    await showInForm(tester, find.text('اسم المنتج'), up: true);
    await shoot(tester, 'product_form_errors_light');
  });

  testWidgets("a used product code: the server's message", (tester) async {
    await openProductForm(tester);
    await fillDentalProduct(tester, code: fakeCatalog.first.productCode);
    await tapInForm(tester, save);
    final code = formField('رمز المنتج (اختياري)');
    await showInForm(tester, code, up: true);
    await tester.ensureVisible(code);
    await shoot(tester, 'product_form_code_used_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a barcode of another product $theme', (tester) async {
      await openProductForm(tester, dark: dark);
      await fillDentalProduct(tester);
      await enterInForm(
        tester,
        'الباركود (اختياري)',
        fakeCatalog.first.barcode!,
      );
      await tapInForm(tester, save);
      await shoot(tester, 'product_form_barcode_used_$theme');
    });
  }

  /// Chooses [chosen] from the library and decodes every image shown.
  Future<void> choosePhotos(
    WidgetTester tester,
    List<PickedPhoto> chosen,
  ) async {
    (sl<PhotoPicker>() as FakePhotoPicker).next = PhotoPicked(chosen);
    await tapInForm(tester, find.widgetWithText(AppButton, 'إضافة صورة'));
    await tester.tap(find.widgetWithText(AppButton, 'اختيار من الصور'));
    await settle(tester);
    await tester.runAsync(() async {
      for (final photo in chosen) {
        await precacheImage(
          MemoryImage(photo.bytes),
          tester.element(find.byType(App)),
        );
      }
    });
    await settle(tester);
  }

  testWidgets('a photo chosen', (tester) async {
    await openProductForm(tester);
    await fillDentalProduct(tester);
    await choosePhotos(tester, [samplePhoto]);
    await tester.ensureVisible(find.text('صور المنتج (اختياري)'));
    await settle(tester);
    await shoot(tester, 'product_form_photo_light');
  });

  for (final (name, dark, scale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('text_scale_1_3', false, 1.3),
  ]) {
    testWidgets('several photos chosen $name', (tester) async {
      await openProductForm(tester, dark: dark, textScale: scale);
      await choosePhotos(tester, numberedPhotos.take(5).toList());
      await tester.ensureVisible(find.text('صور المنتج (اختياري)'));
      await settle(tester);
      await shoot(tester, 'product_form_photos_$name');
    });
  }

  testWidgets('the form at 1.3x text', (tester) async {
    await openProductForm(tester, textScale: 1.3);
    await tapInForm(tester, find.text('مستلزمات طب الأسنان'));
    await shoot(tester, 'product_form_light_text130');
  });
}
