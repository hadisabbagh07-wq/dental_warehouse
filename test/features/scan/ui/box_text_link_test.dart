import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/products/ui/widgets/catalog_product_card_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_candidate_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/box_text.dart';
import '../../../helpers/catalog_app.dart';
import '../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../helpers/pump_component.dart';
import '../../../helpers/sale_app.dart';
import '../../../helpers/scripted_editor.dart';

VoidCallback? _button(WidgetTester tester, String label) =>
    tester.widget<AppButton>(find.widgetWithText(AppButton, label)).onPressed;

bool? _ticked(WidgetTester tester, int i) =>
    tester.widget<Checkbox>(boxChecks.at(i)).value;

Future<List<String>> _textsOf(ScriptedCatalogRepo repo, int id) async =>
    (await repo.inner.latest(id)).dataOrNull!.recognitionTexts;

void main() {
  final product = fakeCatalog.first;
  final card = find.byType(CatalogProductCardWidget).first;

  group('after "بحث بالاسم"', () {
    testWidgets('an admin links the chosen line, corrected, then the product '
        'opens', (tester) async {
      final repo = await pumpCatalogApp(tester, token: adminToken);
      await repo.inner.setRecognitionTexts(product.id, ['Old']);
      await searchAfterPhoto(tester, product.productCode);
      await tapShown(tester, card);

      expect(find.text('ربط نص العلبة بهذا المنتج'), findsOneWidget);
      expect(boxFields, findsNWidgets(3));
      for (final (i, line) in boxLines.indexed) {
        expect(
          tester.widget<TextField>(boxFields.at(i)).controller!.text,
          line,
        );
        expect(_ticked(tester, i), isFalse);
      }
      expect(_button(tester, 'ربط بالمنتج'), isNull);
      await tester.expectAccessible();

      await tapShown(tester, boxChecks.at(1));
      // Correcting a line ticks it.
      await tester.enterText(boxFields.first, 'Prettau');
      await settle(tester);
      expect(_ticked(tester, 0), isTrue);
      await tapShown(tester, find.text('ربط بالمنتج'));

      expect(boxSheet, findsNothing);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
      expect(find.text('تم ربط نص العلبة بالمنتج'), findsOneWidget);
      expect(await _textsOf(repo, product.id), ['Old', 'Prettau', '7018A2']);
    });

    testWidgets('"ليس الآن" saves nothing and does not ask again', (
      tester,
    ) async {
      final repo = await pumpCatalogApp(tester, token: adminToken);
      await searchAfterPhoto(tester, product.productCode);
      await tapShown(
        tester,
        find.descendant(of: card, matching: find.byType(AddButton)),
      );
      expect(boxSheet, findsOneWidget);
      await tapShown(tester, find.text('ليس الآن'));
      expect(boxSheet, findsNothing);
      expect(await _textsOf(repo, product.id), isEmpty);
      await tapShown(tester, card);
      expect(boxSheet, findsNothing);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
    });

    testWidgets('a worker just opens the product', (tester) async {
      await pumpCatalogApp(tester);
      await searchAfterPhoto(tester, product.productCode);
      await tapShown(tester, card);
      expect(boxSheet, findsNothing);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
    });

    testWidgets('five texts already: asks which to remove', (tester) async {
      final repo = await pumpCatalogApp(tester, token: adminToken);
      await repo.inner.setRecognitionTexts(product.id, [
        for (var i = 1; i < 6; i++) 'OLD $i',
      ]);
      await searchAfterPhoto(tester, product.productCode);
      await tapShown(tester, card);
      await tapShown(tester, boxChecks.first);
      await tapShown(tester, find.text('ربط بالمنتج'));

      expect(find.text('نصوص المنتج مكتملة'), findsOneWidget);
      expect(find.text('اختر نصاً واحداً للحذف'), findsOneWidget);
      expect(_button(tester, 'حذف وربط'), isNull);
      expect(await _textsOf(repo, product.id), hasLength(5));
      // Not the text contrast guideline: it reads the checkbox outline as
      // the text of the row.
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tapShown(tester, find.text('OLD 2'));
      await tapShown(tester, find.text('حذف وربط'));
      expect(await _textsOf(repo, product.id), [
        'OLD 1',
        'OLD 3',
        'OLD 4',
        'OLD 5',
        'Zirkonzahn Prettau',
      ]);
    });

    testWidgets("the server's warnings are shown before going on", (
      tester,
    ) async {
      final repo = await pumpCatalogApp(tester, token: adminToken);
      await repo.inner.setRecognitionTexts(2, ['7018A2']);
      await searchAfterPhoto(tester, product.productCode);
      await tapShown(tester, card);
      await tapShown(tester, boxChecks.at(1));
      await tapShown(tester, find.text('ربط بالمنتج'));
      expect(find.textContaining('النص «7018A2» موجود أيضاً'), findsOneWidget);
      await tapShown(tester, find.text('تم'));
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
    });

    testWidgets('a failure keeps the choice and says why', (tester) async {
      await pumpCatalogApp(
        tester,
        token: adminToken,
        editor: RefusingEditor(product, const ApiError(ApiErrorType.network)),
      );
      await searchAfterPhoto(tester, product.productCode);
      await tapShown(tester, card);
      await tapShown(tester, boxChecks.first);
      await tapShown(tester, find.text('ربط بالمنتج'));
      expect(boxSheet, findsOneWidget);
      expect(_ticked(tester, 0), isTrue);
      expect(_button(tester, 'ربط بالمنتج'), isNotNull);
    });
  });

  group('weak match', () {
    testWidgets('an admin links the text, then the product opens', (
      tester,
    ) async {
      final repo = await pumpCatalogApp(tester, token: adminToken);
      await photographBox(tester, match: 9);
      await tapShown(tester, find.byType(PhotoCandidateWidget));
      await tapShown(tester, find.text('فتح المنتج'));
      await tapShown(tester, boxChecks.at(1));
      await tapShown(tester, find.text('ربط بالمنتج'));
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
      expect(await _textsOf(repo, 9), ['7018A2']);
    });

    testWidgets('a worker just confirms', (tester) async {
      await pumpCatalogApp(tester);
      await photographBox(tester, match: 9);
      await tapShown(tester, find.byType(PhotoCandidateWidget));
      await tapShown(tester, find.text('فتح المنتج'));
      expect(boxSheet, findsNothing);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
    });
  });

  group('sale', () {
    for (final (role, admin) in [('admin', true), ('worker', false)]) {
      testWidgets('the product is added first; the link is for an admin only: '
          '$role', (tester) async {
        final app = admin
            ? await pumpSaleApp(tester, token: adminToken)
            : await pumpSaleApp(tester);
        await searchAfterPhoto(tester, product.productCode);
        await tapShown(tester, find.byType(AddButton).first);
        expect(boxSheet, admin ? findsOneWidget : findsNothing);
        if (admin) {
          await tapShown(tester, boxChecks.at(1));
          await tapShown(tester, find.text('ربط بالمنتج'));
        }
        expect(await _textsOf(app.lookup, product.id), [if (admin) '7018A2']);
        expect(find.text(product.name), findsWidgets);
      });
    }
  });
}
