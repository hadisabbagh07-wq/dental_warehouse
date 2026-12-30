import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RecognitionTexts.clean', () {
    test('trims, joins spaces, drops blanks and repeats, keeps the order', () {
      expect(
        RecognitionTexts.clean([
          '  Filtek   Z350 ',
          '',
          '7018A2',
          'filtek z350',
        ]),
        ['Filtek Z350', '7018A2'],
      );
    });
  });

  test('" | " separates texts in the Excel file, so none keeps it', () {
    expect(RecognitionTexts.clean(['REF | 7018', '| Filtek |', 'A|B', '|']), [
      'REF 7018',
      'Filtek',
      'A|B',
    ]);
  });

  group('RecognitionTexts.linesOf', () {
    test('a line longer than the server takes is cut', () {
      final line = RecognitionTexts.linesOf('AB ' * 60).single;
      expect(line.length, lessThanOrEqualTo(RecognitionTexts.maxLength));
      expect(line, startsWith('AB AB'));
      expect(line, endsWith('AB'));
    });

    test('the lines read from the photo, as printed', () {
      expect(
        RecognitionTexts.linesOf('3M  ESPE\n\nFiltek Z350 XT\r\nREF 7018A2'),
        ['3M ESPE', 'Filtek Z350 XT', 'REF 7018A2'],
      );
    });

    test('leaves out noise, repeats and lines without Latin or digits', () {
      expect(
        RecognitionTexts.linesOf('Filtek\n--\nA2\nحشوة\nFILTEK\n12345\n* .'),
        ['Filtek', '12345'],
      );
    });

    test('nothing read, no lines', () {
      expect(RecognitionTexts.linesOf(''), isEmpty);
    });
  });

  group('RecognitionTexts.merge', () {
    test('adds after what the product has, and never replaces it', () {
      expect(RecognitionTexts.merge(['Filtek', '7018A2'], ['Z350 XT']), [
        'Filtek',
        '7018A2',
        'Z350 XT',
      ]);
    });

    test('a text the product already has is not added twice', () {
      expect(RecognitionTexts.merge(['Filtek'], ['FILTEK']), ['Filtek']);
    });

    test('removing makes room', () {
      expect(
        RecognitionTexts.merge(['a1', 'b2', 'c3'], ['d4'], removing: {'b2'}),
        ['a1', 'c3', 'd4'],
      );
    });
  });
}
