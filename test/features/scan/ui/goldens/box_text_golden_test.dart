@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/widgets/catalog_product_card_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/box_text.dart';
import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show adminToken;

/// "ربط نص العلبة بهذا المنتج" after a photo (admin). These images are the
/// PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  final product = fakeCatalog.first;

  Future<void> golden(
    WidgetTester tester,
    String name, {
    bool dark = false,
    double textScale = 1,
    List<String> texts = const [],
    List<String> elsewhere = const [],
    bool save = false,
  }) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      dark: dark,
      textScale: textScale,
    );
    await repo.inner.setRecognitionTexts(product.id, texts);
    await repo.inner.setRecognitionTexts(2, elsewhere);
    await searchAfterPhoto(tester, product.productCode);
    await tapShown(tester, find.byType(CatalogProductCardWidget).first);
    await tapShown(tester, boxChecks.at(1));
    if (save) await tapShown(tester, find.text('ربط بالمنتج'));
    if (texts.isNotEmpty) await tapShown(tester, find.text(texts[1]));
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  const full = ['Filtek Z350', 'A2 BODY', '6028A2B', '3M ESPE', 'REF 7018'];
  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('the lines of the photo $theme', (tester) async {
      await golden(tester, 'box_text_lines_$theme', dark: dark);
    });

    testWidgets('five texts already $theme', (tester) async {
      await golden(
        tester,
        'box_text_full_$theme',
        dark: dark,
        texts: full,
        save: true,
      );
    });
  }

  testWidgets("the server's warning", (tester) async {
    await golden(
      tester,
      'box_text_warning_light',
      elsewhere: [boxLines[1]],
      save: true,
    );
  });

  testWidgets('text scale 1.3', (tester) async {
    await golden(tester, 'box_text_lines_text_scale_1_3', textScale: 1.3);
  });

  testWidgets('five texts already, text scale 1.3', (tester) async {
    await golden(
      tester,
      'box_text_full_text_scale_1_3',
      textScale: 1.3,
      texts: full,
      save: true,
    );
  });
}
