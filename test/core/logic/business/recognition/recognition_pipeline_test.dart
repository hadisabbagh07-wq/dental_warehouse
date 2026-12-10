import 'dart:async';

import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_pipeline.dart';
import 'package:flutter_test/flutter_test.dart';

const _image = CapturedImage(path: '/tmp/photo.jpg');

final class _Recognizer implements ProductRecognizer {
  new(this.source, this.answer);

  @override
  final RecognitionSource source;
  final FutureOr<List<RecognitionCandidate>> Function() answer;
  int calls = 0;

  @override
  Future<List<RecognitionCandidate>> recognize(CapturedImage image) async {
    calls++;
    return await answer();
  }
}

RecognitionCandidate _c(int id, double score, RecognitionSource source) =>
    RecognitionCandidate(productId: id, score: score, source: source);

const RecognitionSource _barcode = RecognitionSource.barcode;
const RecognitionSource _ocr = RecognitionSource.ocr;
const RecognitionSource _similarity = RecognitionSource.similarity;

void main() {
  test('runs every recognizer and ranks best first', () async {
    final a = _Recognizer(
      _similarity,
      () => [_c(1, .4, _similarity), _c(2, .7, _similarity)],
    );
    final b = _Recognizer(_ocr, () => [_c(3, .6, _ocr)]);
    final result = await RecognitionPipeline([a, b]).run(_image);
    expect(a.calls, 1);
    expect(b.calls, 1);
    expect(result.candidates.map((c) => c.productId), [2, 3, 1]);
    expect(result.failed, isEmpty);
  });

  test('two sources agreeing on a product lift it', () async {
    final result = await RecognitionPipeline([
      _Recognizer(
        _similarity,
        () => [_c(1, .6, _similarity), _c(2, .65, _similarity)],
      ),
      _Recognizer(_ocr, () => [_c(1, .5, _ocr)]),
    ]).run(_image);
    final first = result.candidates.first;
    expect(first.productId, 1);
    expect(first.score, closeTo(.7, 1e-9)); // .6 best + .1 agreement
    expect(first.sources, {_similarity, _ocr});
    expect(result.candidates[1].sources, {_similarity});
  });

  test('a barcode match scores 1 and is still only a candidate', () async {
    final result = await RecognitionPipeline([
      _Recognizer(_barcode, () => [_c(9, 1, _barcode)]),
      _Recognizer(_similarity, () => [_c(9, .8, _similarity)]),
    ]).run(_image);
    expect(result.candidates.single.score, 1); // capped at 1
    expect(result.candidates.single.confidence, RecognitionConfidence.high);
  });

  test('keeps at most maxResults and drops weak ones', () async {
    final result = await RecognitionPipeline([
      _Recognizer(
        _similarity,
        () => [for (var i = 1; i <= 8; i++) _c(i, i / 10, _similarity)],
      ),
    ]).run(_image);
    // .1 and .2 are below the .25 floor; 8..4 are the best 5.
    expect(result.candidates.map((c) => c.productId), [8, 7, 6, 5, 4]);
  });

  test(
    'a failing or slow recognizer is reported, the rest still count',
    () async {
      final result = await RecognitionPipeline([
        _Recognizer(_similarity, () => throw StateError('offline')),
        _Recognizer(
          _barcode,
          () => Completer<List<RecognitionCandidate>>().future,
        ),
        _Recognizer(_ocr, () => [_c(4, .5, _ocr)]),
      ], timeout: const Duration(milliseconds: 10)).run(_image);
      expect(result.candidates.single.productId, 4);
      expect(result.failed, {_similarity, _barcode});
    },
  );

  test('a recognizer naming a product twice keeps its best score', () async {
    final result = await RecognitionPipeline([
      _Recognizer(_ocr, () => [_c(1, .3, _ocr), _c(1, .6, _ocr)]),
    ]).run(_image);
    expect(result.candidates.single.score, .6);
  });

  test('scores outside 0..1 are clamped', () async {
    final result = await RecognitionPipeline([
      _Recognizer(
        _similarity,
        () => [_c(1, 7, _similarity), _c(2, -1, _similarity)],
      ),
    ]).run(_image);
    expect(result.candidates.single.score, 1);
  });

  test('ties: more sources, then lower product id', () async {
    final result = await RecognitionPipeline([
      _Recognizer(
        _similarity,
        () => [
          _c(5, .6, _similarity),
          _c(3, .5, _similarity),
          _c(4, .6, _similarity),
        ],
      ),
      _Recognizer(_ocr, () => [_c(3, .5, _ocr)]),
    ]).run(_image);
    // 3 = .5 + .1 = .6 with two sources, so it beats 4 and 5.
    expect(result.candidates.map((c) => c.productId), [3, 4, 5]);
  });

  test('nothing found is an empty result, not a failure', () async {
    final result = await RecognitionPipeline([
      _Recognizer(_ocr, () => const []),
    ]).run(_image);
    expect(result.isEmpty, isTrue);
    expect(result.failed, isEmpty);
    expect(result.allFailed, isFalse);
  });

  test('allFailed when every recognizer failed', () async {
    final result = await RecognitionPipeline([
      _Recognizer(_ocr, () => throw StateError('x')),
    ]).run(_image);
    expect(result.allFailed, isTrue);
  });

  test('settings are checked', () {
    expect(() => RecognitionPipeline(const []), throwsArgumentError);
    expect(
      () => RecognitionPipeline([
        _Recognizer(_ocr, () => const []),
      ], maxResults: 0),
      throwsArgumentError,
    );
  });

  group('confidenceOf', () {
    test('high from .8, medium from .5, low below', () {
      expect(confidenceOf(1), RecognitionConfidence.high);
      expect(confidenceOf(.8), RecognitionConfidence.high);
      expect(confidenceOf(.79), RecognitionConfidence.medium);
      expect(confidenceOf(.5), RecognitionConfidence.medium);
      expect(confidenceOf(.49), RecognitionConfidence.low);
    });
  });

  test('candidates compare by value', () {
    expect(_c(1, .5, _ocr), _c(1, .5, _ocr));
    expect(_c(1, .5, _ocr).hashCode, _c(1, .5, _ocr).hashCode);
    expect(_c(1, .5, _ocr), isNot(_c(1, .5, _similarity)));
  });

  test('ranked candidates compare by value, sources in any order', () {
    const a = RankedCandidate(
      productId: 1,
      score: .5,
      sources: {_ocr, _barcode},
    );
    const b = RankedCandidate(
      productId: 1,
      score: .5,
      sources: {_barcode, _ocr},
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(
      a,
      isNot(const RankedCandidate(productId: 1, score: .5, sources: {_ocr})),
    );
    expect(a.toString(), contains('RankedCandidate(1'));
    expect(_c(1, .5, _ocr).toString(), contains('ocr'));
  });

  test('a photo can carry the text read on the device', () {
    final withText = _image.withOcrText('Septanest');
    expect(withText.path, _image.path);
    expect(withText.ocrText, 'Septanest');
  });
}
