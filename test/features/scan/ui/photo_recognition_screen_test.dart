import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/photo_barcode_reader.dart';
import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/ui/screens/photo_recognition_screen.dart';
import 'package:dental_warehouse/features/scan/ui/screens/scan_screen.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_camera_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_candidate_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/catalog_app.dart';
import '../../../helpers/customers_app.dart' show settle;
import '../../../helpers/sale_app.dart';
import '../../../helpers/scan_fakes.dart';

FakeRecognitionRepo get _server => sl<RecognitionRepo>() as FakeRecognitionRepo;
FakeScannerViewFactory get _scanner =>
    sl<ScannerViewFactory>() as FakeScannerViewFactory;
FakePhotoCameraViewFactory get _camera =>
    sl<PhotoCameraViewFactory>() as FakePhotoCameraViewFactory;
FakePhotoTextReader get _text => sl<PhotoTextReader>() as FakePhotoTextReader;
FakePhotoBarcodeReader get _codes =>
    sl<PhotoBarcodeReader>() as FakePhotoBarcodeReader;
FakePhotoFiles get _files => sl<PhotoFiles>() as FakePhotoFiles;

/// Products 9 and 13 have no barcode (labels DW-000009, DW-000013).
void _answer() => _server.answer = const Success([
  RecognitionCandidate(
    productId: 9,
    score: .82,
    source: RecognitionSource.similarity,
  ),
  RecognitionCandidate(
    productId: 13,
    score: .61,
    source: RecognitionSource.similarity,
  ),
  RecognitionCandidate(
    productId: 14,
    score: .33,
    source: RecognitionSource.similarity,
  ),
]);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _openPhoto(WidgetTester tester) async {
  await tester.tap(find.byType(ScanButton));
  await settle(tester);
  await _tap(tester, find.text('لا يوجد رمز؟ صوّر المنتج'));
}

Future<void> _takePhoto(WidgetTester tester) =>
    _tap(tester, find.text('التقط صورة'));

AppButton _button(WidgetTester tester, String label) => tester.widget(
  find.ancestor(of: find.text(label), matching: find.byType(AppButton)),
);

SaleDraftReady _sale(WidgetTester tester) =>
    tester.element(find.byType(AppSearchField)).read<SaleDraftCubit>().state
        as SaleDraftReady;

void main() {
  group('from the sale scanner', () {
    testWidgets('the scanner lets go of the camera while the photo is open', (
      tester,
    ) async {
      await pumpSaleApp(tester);
      await _openPhoto(tester);
      expect(find.byType(PhotoRecognitionScreen), findsOneWidget);
      expect(_scanner.calls, ['pause']);
      await _tap(tester, find.byTooltip('إغلاق'));
      // Closing adds nothing and the scanner reads again.
      expect(find.byType(ScanScreen), findsOneWidget);
      expect(_scanner.calls, ['pause', 'resume']);
      expect(find.text('لم يُضف شيء بعد'), findsOneWidget);
    });

    testWidgets('candidates best first; nothing added until confirmed', (
      tester,
    ) async {
      await pumpSaleApp(tester);
      _answer();
      await _openPhoto(tester);
      await _takePhoto(tester);

      expect(find.text('اختر المنتج الصحيح'), findsOneWidget);
      expect(find.byType(PhotoCandidateWidget), findsNWidgets(3));
      expect(find.text('تطابق عالٍ'), findsOneWidget);
      expect(find.text('تطابق متوسط'), findsOneWidget);
      expect(find.text('تطابق ضعيف'), findsOneWidget);
      // Even a strong match is not chosen for the worker.
      expect(_button(tester, 'إضافة إلى الفاتورة').onPressed, isNull);
      // The photo is gone once analysed.
      expect(_files.deleted, contains('/fake/photo-1.jpg'));

      await _tap(tester, find.byType(PhotoCandidateWidget).at(1));
      expect(_button(tester, 'إضافة إلى الفاتورة').onPressed, isNotNull);
      await _tap(tester, find.text('إضافة إلى الفاتورة'));

      // Back on the scanner, counted like a scanned item.
      expect(find.byType(ScanScreen), findsOneWidget);
      expect(find.text('أُضيف منتج واحد'), findsOneWidget);
      await _tap(tester, find.text('تم'));
      expect(_sale(tester).draft.lines.single.productId.value, 13);
    });

    testWidgets('none of these: search by name closes both screens', (
      tester,
    ) async {
      await pumpSaleApp(tester);
      _answer();
      await _openPhoto(tester);
      await _takePhoto(tester);
      await _tap(tester, find.text('ليس أياً منها؟ بحث بالاسم'));
      expect(find.byType(ScanScreen), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.focusNode?.hasFocus, isTrue);
      expect(_sale(tester).draft.lines, isEmpty);
    });
  });

  group('from the catalog scanner', () {
    testWidgets('the confirmed product opens', (tester) async {
      await pumpCatalogApp(tester);
      _answer();
      await _openPhoto(tester);
      await _takePhoto(tester);
      await _tap(tester, find.byType(PhotoCandidateWidget).first);
      await _tap(tester, find.text('فتح المنتج'));
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
    });

    testWidgets('offline: device results with a notice', (tester) async {
      await pumpCatalogApp(tester);
      _server.offline = true;
      _text.text = 'REF CMP-102 LOT 4471';
      await _openPhoto(tester);
      await _takePhoto(tester);
      expect(
        find.text(
          'خدمة التعرّف بالصورة غير متاحة الآن: '
          'النتائج من قراءة الجهاز فقط وقد تكون ناقصة.',
        ),
        findsOneWidget,
      );
      expect(find.byType(PhotoCandidateWidget), findsWidgets);
    });

    testWidgets('nothing matched: retake opens the camera again', (
      tester,
    ) async {
      await pumpCatalogApp(tester);
      _server.answer = const Success([]);
      await _openPhoto(tester);
      await _takePhoto(tester);
      expect(find.text('لم نتعرّف على المنتج'), findsOneWidget);
      await _tap(tester, find.text('صوّر مرة أخرى'));
      expect(find.text('التقط صورة'), findsOneWidget);
      await _takePhoto(tester);
      expect(_camera.taken, 2);
    });

    testWidgets('nothing matched offline says so', (tester) async {
      await pumpCatalogApp(tester);
      _server.offline = true;
      await _openPhoto(tester);
      await _takePhoto(tester);
      expect(
        find.textContaining('غير متاحة الآن، والجهاز لم يجد تطابقاً'),
        findsOneWidget,
      );
    });

    testWidgets('every way failed: the error, then search by name', (
      tester,
    ) async {
      await pumpCatalogApp(tester);
      _server.offline = true;
      _text.fail = true;
      _codes.fail = true;
      await _openPhoto(tester);
      await _takePhoto(tester);
      expect(find.text('تعذّر التعرّف على المنتج'), findsOneWidget);
      await _tap(tester, find.text('بحث بالاسم'));
      expect(find.byType(ScanScreen), findsNothing);
    });

    testWidgets('a failed capture says so and allows another try', (
      tester,
    ) async {
      await pumpCatalogApp(tester);
      await _openPhoto(tester);
      _camera.fail = true;
      await _takePhoto(tester);
      expect(find.text('تعذّر التقاط الصورة. حاول مرة أخرى.'), findsOneWidget);
      _camera.fail = false;
      _answer();
      await _takePhoto(tester);
      expect(find.byType(PhotoCandidateWidget), findsNWidgets(3));
    });

    testWidgets('the torch switches the photo flash', (tester) async {
      await pumpCatalogApp(tester);
      await _openPhoto(tester);
      await _tap(tester, find.byTooltip('تشغيل الفلاش'));
      expect(_camera.torch, isTrue);
    });
  });
}
