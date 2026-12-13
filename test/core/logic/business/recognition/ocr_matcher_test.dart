import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:flutter_test/flutter_test.dart';

const _catalog = [
  OcrCatalogEntry(
    productId: 1,
    name: 'كومبوزيت ضوئي فيلتك Z350 XT لون A2',
    brand: '3M',
    sku: 'CMP-101',
  ),
  OcrCatalogEntry(
    productId: 2,
    name: 'كومبوزيت ضوئي فيلتك Z350 XT لون A3',
    brand: '3M',
    sku: 'CMP-102',
  ),
  OcrCatalogEntry(
    productId: 3,
    name: 'مخدر أرتيكائين Septanest 4% مع أدرينالين',
    brand: 'Septodont',
    sku: 'ANS-201',
  ),
  OcrCatalogEntry(
    productId: 4,
    name: 'إسمنت زجاجي Fuji IX GP',
    brand: 'GC',
    sku: 'CEM-301',
  ),
];

List<int> _ids(List<RecognitionCandidate> found) => [
  for (final c in found) c.productId,
];

void main() {
  test('a SKU printed on the box is a strong match', () {
    final found = matchOcrText('Batch 2231\nREF CMP-102\nEXP 2027', _catalog);
    expect(found.first.productId, 2);
    expect(found.first.score, greaterThanOrEqualTo(.9));
    expect(found.first.source, RecognitionSource.ocr);
  });

  test('a SKU split by OCR (no dash, odd case) still matches', () {
    expect(_ids(matchOcrText('ref cmp 101', _catalog)).first, 1);
  });

  test('Latin words of the name and the brand rank the product', () {
    final found = matchOcrText('Septodont\nSeptanest\n4% 1:100 000', _catalog);
    expect(found.first.productId, 3);
    expect(confidenceOf(found.first.score), isNot(RecognitionConfidence.low));
  });

  test('shared words give several candidates, best first', () {
    final found = matchOcrText('3M ESPE Filtek Z350 XT A3 Universal', _catalog);
    // Both shades share Z350 / XT / 3M; only product 2 has A3.
    expect(_ids(found).take(2), [2, 1]);
    expect(found[0].score, greaterThan(found[1].score));
  });

  test('one OCR slip in a long word is forgiven', () {
    // "Septanest" read as "Septanes1".
    expect(_ids(matchOcrText('Septanes1 Septodont', _catalog)).first, 3);
  });

  test('short noise words alone match nothing', () {
    expect(matchOcrText('IX GP 4%', _catalog), isEmpty);
    expect(matchOcrText('', _catalog), isEmpty);
    expect(matchOcrText('LOT EXP', _catalog), isEmpty);
  });

  test('a brand alone is weak, not a match', () {
    expect(matchOcrText('GC', _catalog), isEmpty);
  });

  test('returns at most max candidates', () {
    expect(matchOcrText('3M Z350 XT', _catalog, max: 1), hasLength(1));
  });

  test('ocrTokens folds case, Arabic forms and punctuation', () {
    expect(ocrTokens('Fuji-IX, GP/أرتيكائين'), [
      'fuji',
      'ix',
      'gp',
      'ارتيكائين',
    ]);
  });

  test('withinOneEdit', () {
    expect(withinOneEdit('septanest', 'septanes1'), isTrue);
    expect(withinOneEdit('septanest', 'septanst'), isTrue);
    expect(withinOneEdit('septanest', 'xseptanest'), isTrue);
    expect(withinOneEdit('septanest', 'septodont'), isFalse);
    expect(withinOneEdit('abc', 'abcde'), isFalse);
  });
}
