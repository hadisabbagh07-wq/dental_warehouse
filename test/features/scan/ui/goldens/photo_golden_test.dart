@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/photo_barcode_reader.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_camera_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_candidate_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show settle;
import '../../../../helpers/sale_app.dart';
import '../../../../helpers/scan_fakes.dart';

/// Recognition by photo over a still "camera" (no camera runs in tests),
/// light and dark. The same for Worker and Admin (no prices shown).
/// These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  FakeRecognitionRepo server() => sl<RecognitionRepo>() as FakeRecognitionRepo;
  FakePhotoTextReader text() => sl<PhotoTextReader>() as FakePhotoTextReader;

  void answer() => server().answer = const Success([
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

  Future<void> shot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> openPhoto(WidgetTester tester) async {
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
    await tap(tester, find.text('لا يوجد رمز؟ صوّر المنتج'));
  }

  Future<void> take(WidgetTester tester) =>
      tap(tester, find.text('التقط صورة'));

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('photo camera $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      await openPhoto(tester);
      await shot(tester, 'photo_camera_$theme');
    });

    testWidgets('analysing $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      final gate = Completer<void>();
      addTearDown(gate.complete);
      text().gate = gate;
      await openPhoto(tester);
      await take(tester);
      await shot(tester, 'photo_analysing_$theme');
    });

    testWidgets('candidates, none chosen yet $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      answer();
      await openPhoto(tester);
      await take(tester);
      await shot(tester, 'photo_results_$theme');
    });

    testWidgets('candidates, one chosen $theme', (tester) async {
      await pumpSaleApp(tester, dark: dark);
      answer();
      await openPhoto(tester);
      await take(tester);
      await tap(tester, find.byType(PhotoCandidateWidget).at(1));
      await shot(tester, 'photo_results_chosen_$theme');
    });

    testWidgets('offline, device results $theme', (tester) async {
      await pumpCatalogApp(tester, dark: dark);
      server().offline = true;
      text().text = 'Filtek Z350 XT A3\nREF CMP-102';
      await openPhoto(tester);
      await take(tester);
      await shot(tester, 'photo_results_offline_$theme');
    });

    testWidgets('nothing matched $theme', (tester) async {
      await pumpCatalogApp(tester, dark: dark);
      server().answer = const Success([]);
      await openPhoto(tester);
      await take(tester);
      await shot(tester, 'photo_empty_$theme');
    });

    testWidgets('recognition failed $theme', (tester) async {
      await pumpCatalogApp(tester, dark: dark);
      server().offline = true;
      text().fail = true;
      (sl<PhotoBarcodeReader>() as FakePhotoBarcodeReader).fail = true;
      await openPhoto(tester);
      await take(tester);
      await shot(tester, 'photo_failed_$theme');
    });

    testWidgets('photo not taken $theme', (tester) async {
      await pumpCatalogApp(tester, dark: dark);
      await openPhoto(tester);
      (sl<PhotoCameraViewFactory>() as FakePhotoCameraViewFactory).fail = true;
      await take(tester);
      await shot(tester, 'photo_capture_failed_$theme');
    });
  }
}
