import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_sheet_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../helpers/fake_connection.dart';
import '../../../../helpers/product_edit.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/scripted_editor.dart';

final Finder _field = find.descendant(
  of: find.byType(RecognitionTextsSheetWidget),
  matching: find.byType(TextField),
);

VoidCallback? _button(WidgetTester tester, String label) =>
    tester.widget<AppButton>(find.widgetWithText(AppButton, label)).onPressed;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  testWidgets('a worker does not see the box texts', (tester) async {
    await pumpCatalogApp(tester, location: '/products/1');
    await scrollToCodes(tester);
    expect(find.byType(RecognitionTextsCardWidget), findsNothing);
    expect(find.text('نصوص العلبة'), findsNothing);
  });

  testWidgets('an admin adds, changes and removes them', (tester) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
    );
    await scrollToCodes(tester);
    expect(find.text('لا توجد نصوص بعد'), findsOneWidget);
    await _tap(tester, find.text('إضافة نصوص العلبة'));
    // One empty field is ready.
    expect(_field, findsOneWidget);
    expect(_button(tester, 'حفظ النصوص'), isNull);
    await tester.enterText(_field, ' Filtek  Z350 ');
    await settle(tester);
    await _tap(tester, find.text('إضافة نص'));
    await tester.enterText(_field.last, '7018A2');
    await settle(tester);
    await tester.expectAccessible();
    await _tap(tester, find.text('حفظ النصوص'));

    expect(find.byType(RecognitionTextsSheetWidget), findsNothing);
    expect(find.text('تم حفظ نصوص العلبة'), findsOneWidget);
    expect(find.text('Filtek Z350'), findsOneWidget);
    expect(find.text('7018A2'), findsOneWidget);

    await _tap(tester, find.text('تعديل نصوص العلبة'));
    await _tap(tester, find.byTooltip('حذف النص 1'));
    await _tap(tester, find.text('حفظ النصوص'));
    expect((await repo.inner.latest(1)).dataOrNull!.recognitionTexts, [
      '7018A2',
    ]);
  });

  testWidgets("the server's warnings stay on the sheet until read", (
    tester,
  ) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
    );
    await repo.inner.setRecognitionTexts(2, ['Filtek']);
    await scrollToCodes(tester);
    await _tap(tester, find.text('إضافة نصوص العلبة'));
    await tester.enterText(_field, 'Filtek');
    await settle(tester);
    await _tap(tester, find.text('حفظ النصوص'));
    expect(find.textContaining('النص «Filtek» موجود أيضاً'), findsOneWidget);
    // Saved already.
    expect(find.text('Filtek'), findsOneWidget);
    await _tap(tester, find.text('تم'));
    expect(find.byType(RecognitionTextsSheetWidget), findsNothing);
  });

  testWidgets('a refused text says why, and stays typed', (tester) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      editor: RefusingEditor(
        fakeCatalog.first,
        const ApiError(
          ApiErrorType.validation,
          fieldErrors: {
            'recognition_texts.0': ['النص طويل جداً'],
          },
        ),
      ),
    );
    await scrollToCodes(tester);
    await _tap(tester, find.text('إضافة نصوص العلبة'));
    await tester.enterText(_field, 'X' * 300);
    await settle(tester);
    await _tap(tester, find.text('حفظ النصوص'));
    expect(find.text('النص طويل جداً'), findsOneWidget);
    expect(tester.widget<TextField>(_field).controller!.text, 'X' * 300);
  });

  testWidgets('offline: the button is off', (tester) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    (sl<ConnectionService>() as FakeConnection).set(connected: false);
    await settle(tester);
    await scrollToCodes(tester);
    expect(_button(tester, 'إضافة نصوص العلبة'), isNull);
  });
}
