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

  group('recognition texts', () {
    OcrCatalogEntry box(int id, List<String> texts, {String name = 'حشوة'}) =>
        OcrCatalogEntry(
          productId: id,
          name: name,
          sku: 'P-0000$id',
          texts: texts,
        );

    test('name only: the printed name finds an Arabic-named product', () {
      final found = matchOcrText('3M ESPE\nFiltek Universal\nEXP 2027', [
        box(1, ['Filtek Universal']),
        box(2, ['Septanest']),
      ]);
      expect(_ids(found), [1]);
      expect(
        confidenceOf(found.single.score),
        isNot(RecognitionConfidence.low),
      );
      expect(found.single.reason, 'text');
    });

    test('number only: digits match as a code, as strongly as the SKU', () {
      final catalog = [
        box(1, ['12345']),
      ];
      expect(matchOcrText('LOT 88\n12345', catalog).single.score, .9);
      // Another number is another product: a code forgives no slip.
      expect(matchOcrText('12346', catalog), isEmpty);
      expect(
        matchOcrText('7018A3', [
          box(1, ['7018A2']),
        ]),
        isEmpty,
      );
    });

    test('a code inside a longer text forgives no slip either', () {
      final catalog = [
        box(1, ['Ormco 7018A2']),
      ];
      final right = matchOcrText('ORMCO 7018A2', catalog).single;
      final other = matchOcrText('ORMCO 7018A3', catalog).single;
      expect(right.score, .75);
      expect(confidenceOf(other.score), RecognitionConfidence.low);
    });

    test('a code split by OCR, or saved with a dash, still matches', () {
      final catalog = [
        box(1, ['7018A2']),
      ];
      expect(matchOcrText('REF 7018 A2', catalog).single.score, .9);
      expect(matchOcrText('ref 70 18-a2 lot', catalog).single.score, .9);
      expect(
        matchOcrText('7018A2', [
          box(1, ['7018-A2']),
        ]).single.score,
        .9,
      );
    });

    test('two products sharing a text are both offered, equally', () {
      final found = matchOcrText('Filtek Universal', [
        box(2, ['Filtek Universal']),
        box(1, ['99887', 'Filtek Universal']),
      ]);
      expect(_ids(found), [1, 2]);
      expect(found[0].score, found[1].score);
    });

    test('their own codes tell two products with a shared text apart', () {
      final found = matchOcrText('Filtek Universal\n7018A2', [
        box(1, ['Filtek Universal', '7018A1']),
        box(2, ['Filtek Universal', '7018A2']),
      ]);
      expect(_ids(found), [2, 1]);
      expect(found[0].score, greaterThan(found[1].score));
    });

    test('one text is enough: the others do not lower the score', () {
      double score(List<String> texts) =>
          matchOcrText('Filtek Universal', [box(1, texts)]).single.score;
      expect(
        score(['Septanest', 'Filtek Universal', '4711']),
        score(['Filtek Universal']),
      );
    });

    test('a text of short words counts when all of it is there in order', () {
      final catalog = [
        box(1, ['IX GP']),
      ];
      expect(_ids(matchOcrText('GC Fuji IX GP', catalog)), [1]);
      expect(matchOcrText('GP', catalog), isEmpty);
    });

    test('the Latin words of the name still count', () {
      final found = matchOcrText('Septanest', [
        box(1, ['4711'], name: 'مخدر Septanest'),
      ]);
      expect(_ids(found), [1]);
      expect(found.single.reason, 'name');
    });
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
