@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/box_text.dart' show tapShown;
import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../../helpers/product_edit.dart';
import '../../../../../helpers/product_form_app.dart';

/// "نصوص العلبة" (admin): the details card, its sheet and the add-product
/// form. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  const texts = ['Filtek Z350', '6028A2B'];

  Future<void> shoot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> details(
    WidgetTester tester, {
    bool dark = false,
    double textScale = 1,
  }) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      dark: dark,
      textScale: textScale,
      seed: [
        ProductModel.fromJson({
          ...fakeCatalog.first.toJson(),
          'recognition_texts': texts,
        }),
      ],
    );
    await scrollToCodes(tester);
  }

  Future<void> form(
    WidgetTester tester, {
    bool dark = false,
    double textScale = 1,
  }) async {
    await openProductForm(tester, dark: dark, textScale: textScale);
    for (final text in texts) {
      await tapInForm(tester, find.text('إضافة نص'));
      await tester.enterText(
        find.byType(TextField).at(_lastText(tester)),
        text,
      );
      await settle(tester);
    }
    await showInForm(tester, find.text('حفظ المنتج'));
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('details card $theme', (tester) async {
      await details(tester, dark: dark);
      await shoot(tester, 'recognition_texts_card_$theme');
    });

    testWidgets('sheet $theme', (tester) async {
      await details(tester, dark: dark);
      await tapShown(tester, find.text('تعديل نصوص العلبة'));
      await shoot(tester, 'recognition_texts_sheet_$theme');
    });

    testWidgets('add-product form $theme', (tester) async {
      await form(tester, dark: dark);
      await shoot(tester, 'recognition_texts_form_$theme');
    });
  }

  testWidgets('sheet, text scale 1.3', (tester) async {
    await details(tester, textScale: 1.3);
    await tapShown(tester, find.text('تعديل نصوص العلبة'));
    await shoot(tester, 'recognition_texts_sheet_text_scale_1_3');
  });

  testWidgets('add-product form, text scale 1.3', (tester) async {
    await form(tester, textScale: 1.3);
    await shoot(tester, 'recognition_texts_form_text_scale_1_3');
  });
}

/// The box text field added last: the description is the only one after it.
int _lastText(WidgetTester tester) =>
    find.byType(TextField).evaluate().length - 2;
