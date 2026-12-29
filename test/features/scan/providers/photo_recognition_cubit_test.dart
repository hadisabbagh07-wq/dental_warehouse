import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_pipeline.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/scan/providers/photo_recognition/photo_recognition_cubit.dart';
import 'package:dental_warehouse/features/scan/repo/barcode_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/fake_ocr_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/image_similarity_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_recognizer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/catalog_app.dart';
import '../../../helpers/scan_fakes.dart';

const _photo = '/fake/photo-1.jpg';

RecognitionCandidate _similar(int id, double score) => RecognitionCandidate(
  productId: id,
  score: score,
  source: RecognitionSource.similarity,
);

void main() {
  late ScriptedCatalogRepo products;
  late FakePhotoTextReader text;
  late FakePhotoBarcodeReader codes;
  late FakePhotoFiles files;
  late FakeRecognitionRepo server;

  setUp(() {
    products = ScriptedCatalogRepo(FakeCatalogRepo(latency: Duration.zero));
    text = FakePhotoTextReader();
    codes = FakePhotoBarcodeReader();
    files = FakePhotoFiles();
    server = FakeRecognitionRepo(latency: Duration.zero);
  });

  PhotoRecognitionCubit build() => PhotoRecognitionCubit(
    RecognitionPipeline([
      BarcodeRecognizer(codes, products),
      const OcrRecognizer(FakeOcrCatalog()),
      ImageSimilarityRecognizer(server, files),
    ]),
    text,
    products,
    files,
  );

  List<int> ids(PhotoRecognitionState s) => switch (s) {
    PhotoRecognitionResults(:final candidates) => [
      for (final c in candidates) c.product.id,
    ],
    _ => const [],
  };

  test('starts on the camera', () {
    expect(build().state, const PhotoRecognitionState.camera());
  });

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'analysing, then the candidates best first; nothing is chosen',
    setUp: () => server.answer = Success([_similar(9, .82), _similar(13, .61)]),
    build: build,
    act: (c) => c.analyse(_photo),
    expect: () => [
      const PhotoRecognitionState.analysing(),
      isA<PhotoRecognitionResults>()
          .having(ids, 'ids', [9, 13])
          .having((s) => s.selected, 'selected', isNull)
          .having((s) => s.failed, 'failed', isEmpty)
          .having(
            (s) => s.candidates.first.confidence,
            'confidence',
            RecognitionConfidence.high,
          ),
    ],
    verify: (_) {
      expect(text.paths, [_photo]);
      // The photo and its upload copy are both deleted.
      expect(files.deleted, containsAll([_photo, '${_photo}_1024.jpg']));
    },
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'a code and the text agreeing with the server rank first',
    setUp: () {
      codes.codes = ['BUR-113'];
      server.answer = Success([_similar(9, .82), _similar(13, .61)]);
    },
    build: build,
    act: (c) => c.analyse(_photo),
    skip: 1,
    expect: () => [
      isA<PhotoRecognitionResults>().having(ids, 'ids', [13, 9]),
    ],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'offline: device results, with the similarity named as failed',
    setUp: () {
      server.offline = true;
      text.text = 'REF CMP-102';
    },
    build: build,
    act: (c) => c.analyse(_photo),
    skip: 1,
    expect: () => [
      isA<PhotoRecognitionResults>()
          .having((s) => ids(s).first, 'first', 2)
          .having((s) => s.failed, 'failed', {RecognitionSource.similarity}),
    ],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'recognition busy (503 service_busy): device results, similarity failed',
    setUp: () {
      server.busy = true;
      text.text = 'REF CMP-102';
    },
    build: build,
    act: (c) => c.analyse(_photo),
    skip: 1,
    expect: () => [
      isA<PhotoRecognitionResults>()
          .having((s) => ids(s).first, 'first', 2)
          .having((s) => s.failed, 'failed', {RecognitionSource.similarity}),
    ],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'nothing matched: empty',
    setUp: () => server.answer = const Success([]),
    build: build,
    act: (c) => c.analyse(_photo),
    expect: () => [
      const PhotoRecognitionState.analysing(),
      const PhotoRecognitionState.empty(failed: {}),
    ],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'every way failed: failure, and the photo is still deleted',
    setUp: () {
      server.offline = true;
      text.fail = true;
      codes.fail = true;
    },
    build: build,
    act: (c) => c.analyse(_photo),
    expect: () => [
      const PhotoRecognitionState.analysing(),
      const PhotoRecognitionState.failure(),
    ],
    verify: (_) => expect(files.deleted, contains(_photo)),
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'text reading failed: OCR is named as failed, the rest still answer',
    setUp: () {
      text.fail = true;
      server.answer = Success([_similar(9, .82)]);
    },
    build: build,
    act: (c) => c.analyse(_photo),
    skip: 1,
    expect: () => [
      isA<PhotoRecognitionResults>().having(ids, 'ids', [9]).having(
        (s) => s.failed,
        'failed',
        {RecognitionSource.ocr},
      ),
    ],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'a candidate the catalog no longer has is left out',
    setUp: () => server.answer = Success([_similar(999, .9), _similar(9, .5)]),
    build: build,
    act: (c) => c.analyse(_photo),
    skip: 1,
    expect: () => [
      isA<PhotoRecognitionResults>().having(ids, 'ids', [9]),
    ],
  );

  group('the text to link to the product', () {
    Future<PhotoRecognitionCubit> analysed() async {
      text.text = '3M ESPE\n--\nREF 4711';
      server.answer = Success([_similar(9, .82), _similar(13, .33)]);
      final cubit = build();
      await cubit.analyse(_photo);
      return cubit;
    }

    test('offered for a weak match only', () async {
      final cubit = await analysed();
      expect(cubit.linesToLink, isEmpty);
      cubit.select(9);
      expect(cubit.linesToLink, isEmpty);
      cubit.select(13);
      expect(cubit.linesToLink, ['3M ESPE', 'REF 4711']);
    });

    test('goes with "بحث بالاسم", also when nothing matched', () async {
      final cubit = await analysed()
        ..searchByName();
      expect((cubit.state as PhotoRecognitionDone).outcome.lines, [
        '3M ESPE',
        'REF 4711',
      ]);
      text.text = 'ORMCO 4711';
      server.answer = const Success([]);
      final empty = build();
      await empty.analyse(_photo);
      expect(empty.state, isA<PhotoRecognitionEmpty>());
      empty.searchByName();
      expect((empty.state as PhotoRecognitionDone).outcome.lines, [
        'ORMCO 4711',
      ]);
    });

    test('another photo forgets the last one', () async {
      final cubit = await analysed()
        ..retake();
      text.fail = true;
      await cubit.analyse(_photo);
      cubit.searchByName();
      expect((cubit.state as PhotoRecognitionDone).outcome.lines, isEmpty);
    });
  });

  group('choosing', () {
    Future<PhotoRecognitionCubit> analysed() async {
      server.answer = Success([_similar(9, .82), _similar(13, .61)]);
      final cubit = build();
      await cubit.analyse(_photo);
      return cubit;
    }

    test('confirm does nothing until a product is tapped', () async {
      final cubit = await analysed();
      cubit.confirm();
      expect(cubit.state, isA<PhotoRecognitionResults>());
    });

    test('tap, tap again clears; tap and confirm closes with it', () async {
      final cubit = await analysed()
        ..select(13);
      expect((cubit.state as PhotoRecognitionResults).selected, 13);
      cubit.select(13);
      expect((cubit.state as PhotoRecognitionResults).selected, isNull);
      cubit
        ..select(9)
        ..select(13)
        ..confirm();
      final done = cubit.state as PhotoRecognitionDone;
      expect(done.outcome.product?.id, 13);
      expect(done.outcome.searchByName, isFalse);
    });

    test('retake goes back to the camera', () async {
      final cubit = await analysed()
        ..retake();
      expect(cubit.state, const PhotoRecognitionState.camera());
    });
  });

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'search by name closes with that choice',
    build: build,
    act: (c) => c
      ..searchByName()
      ..searchByName(),
    expect: () => [
      isA<PhotoRecognitionDone>().having(
        (s) => s.outcome.searchByName,
        'searchByName',
        isTrue,
      ),
    ],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'a failed capture says so; select and retake there do nothing new',
    build: build,
    act: (c) => c
      ..captureFailed()
      ..select(1)
      ..confirm(),
    expect: () => [const PhotoRecognitionState.camera(captureFailed: true)],
  );

  blocTest<PhotoRecognitionCubit, PhotoRecognitionState>(
    'a second photo while analysing is deleted, not analysed',
    setUp: () => server.answer = Success([_similar(9, .82)]),
    build: build,
    act: (c) async {
      final first = c.analyse(_photo);
      await c.analyse('/fake/photo-2.jpg');
      await first;
    },
    skip: 1,
    expect: () => [isA<PhotoRecognitionResults>()],
    verify: (_) {
      expect(files.deleted, contains('/fake/photo-2.jpg'));
      expect(text.paths, [_photo]);
    },
  );
}
