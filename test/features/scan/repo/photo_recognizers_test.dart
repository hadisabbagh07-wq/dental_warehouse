import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/scan/repo/barcode_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/fake_ocr_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/image_similarity_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/recognizer_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/catalog_app.dart';
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/scan_fakes.dart';

const _photo = CapturedImage(path: '/fake/photo-1.jpg');

void main() {
  late ScriptedCatalogRepo products;

  setUp(() {
    products = ScriptedCatalogRepo(FakeCatalogRepo(latency: Duration.zero));
  });

  group('BarcodeRecognizer', () {
    late FakePhotoBarcodeReader codes;
    late BarcodeRecognizer recognizer;

    setUp(() {
      codes = FakePhotoBarcodeReader();
      recognizer = BarcodeRecognizer(codes, products);
    });

    test('a known code on the photo is a sure match', () async {
      codes.codes = ['6291000000013', 'CMP-109'];
      final found = await recognizer.recognize(_photo);
      expect(found.map((c) => c.productId), [1, 9]);
      expect(found.map((c) => c.score), [1, 1]);
      expect(recognizer.source, RecognitionSource.barcode);
      expect(found.first.source, RecognitionSource.barcode);
    });

    test('misread and unknown codes are skipped, repeats read once', () async {
      codes.codes = ['6291000000014', '4006381333931', 'CMP-109', 'CMP-109'];
      final found = await recognizer.recognize(_photo);
      expect(found.map((c) => c.productId), [9]);
    });

    test('no code on the photo: nothing', () async {
      expect(await recognizer.recognize(_photo), isEmpty);
    });

    test('a failed lookup fails the recognizer', () async {
      codes.codes = ['CMP-109'];
      products.failure = const ApiError(ApiErrorType.server, statusCode: 500);
      await expectLater(
        recognizer.recognize(_photo),
        throwsA(isA<RecognizerFailure>()),
      );
    });

    test('a failing reader fails the recognizer', () async {
      codes.fail = true;
      await expectLater(recognizer.recognize(_photo), throwsStateError);
    });
  });

  group('OcrRecognizer', () {
    const recognizer = OcrRecognizer(FakeOcrCatalog());

    test('no text read: nothing', () async {
      expect(await recognizer.recognize(_photo), isEmpty);
      expect(await recognizer.recognize(_photo.withOcrText('   ')), isEmpty);
      expect(recognizer.source, RecognitionSource.ocr);
    });

    test('the SKU printed on the box matches its product', () async {
      final found = await recognizer.recognize(
        _photo.withOcrText('3M ESPE\nREF CMP-102\nLOT 4471'),
      );
      expect(found.first.productId, 2);
      expect(found.first.source, RecognitionSource.ocr);
    });
  });

  group('ImageSimilarityRecognizer', () {
    late FakePhotoFiles files;
    late FakeRecognitionRepo repo;
    late ImageSimilarityRecognizer recognizer;

    setUp(() {
      files = FakePhotoFiles();
      repo = FakeRecognitionRepo(latency: Duration.zero);
      recognizer = ImageSimilarityRecognizer(repo, files);
    });

    test('sends a shrunk copy with the text hint, then deletes it', () async {
      repo.answer = const Success([
        RecognitionCandidate(
          productId: 9,
          score: .8,
          source: RecognitionSource.similarity,
        ),
      ]);
      final found = await recognizer.recognize(_photo.withOcrText('CMP'));
      expect(found.single.productId, 9);
      expect(files.shrunk, ['/fake/photo-1.jpg']);
      expect(files.deleted, ['/fake/photo-1.jpg_1024.jpg']);
      expect(recognizer.source, RecognitionSource.similarity);
    });

    test('offline fails the recognizer and still deletes the copy', () async {
      repo.offline = true;
      await expectLater(
        recognizer.recognize(_photo),
        throwsA(
          isA<RecognizerFailure>().having(
            (f) => f.error.type,
            'type',
            ApiErrorType.network,
          ),
        ),
      );
      expect(files.deleted, ['/fake/photo-1.jpg_1024.jpg']);
    });
  });

  group('OcrCatalogSource', () {
    test(
      'the fake one is the active fake catalog with manufacturers',
      () async {
        final entries = await const FakeOcrCatalog().entries();
        expect(entries, hasLength(fakeCatalog.where((p) => p.isActive).length));
        expect(entries.first.brand, '3M');
        expect(entries.first.sku, 'CMP-101');
      },
    );

    test('the cached one is what this device has seen', () async {
      final cache = ProductsCache(FakeCachingServices());
      expect(await CachedOcrCatalog(cache).entries(), isEmpty);
      await cache.saveProducts(fakeCatalog.take(3));
      final entries = await CachedOcrCatalog(cache).entries();
      expect(entries.map((e) => e.productId), [1, 2, 3]);
      await cache.saveProducts([
        ProductModel.fromJson({
          ...fakeCatalog.first.toJson(),
          'recognition_texts': const ['7018A2'],
        }),
      ]);
      expect((await CachedOcrCatalog(cache).entries()).first.texts, ['7018A2']);
      expect(entries.first.brand, '3M');
    });
  });

  test('RecognizerFailure names its error type', () {
    expect(
      const RecognizerFailure(ApiError(ApiErrorType.timeout)).toString(),
      contains('timeout'),
    );
  });
}
