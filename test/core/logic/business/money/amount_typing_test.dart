import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_typing.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

AmountEdit _edit(
  String old,
  String typed, {
  int? cursor,
  Currency currency = Currency.syp,
}) => AmountTyping.reformat(
  old: old,
  typed: typed,
  cursor: cursor ?? typed.length,
  currency: currency,
);

void main() {
  group('group', () {
    test('thousands, any length', () {
      expect(AmountTyping.group(''), '');
      expect(AmountTyping.group('7'), '7');
      expect(AmountTyping.group('999'), '999');
      expect(AmountTyping.group('1000'), '1,000');
      expect(AmountTyping.group('1000000'), '1,000,000');
      expect(AmountTyping.group('1234567.5'), '1,234,567.5');
      expect(AmountTyping.group('.5'), '.5');
    });
  });

  group('typing at the end', () {
    test('1000000 typed one digit at a time', () {
      var text = '';
      for (final d in '1000000'.split('')) {
        final e = _edit(text, '$text$d');
        expect(e.cursor, e.text.length);
        text = e.text;
      }
      expect(text, '1,000,000');
    });

    test('USD keeps two decimals at most', () {
      expect(
        _edit('1,250.5', '1,250.50', currency: Currency.usd),
        const AmountEdit('1,250.50', 8),
      );
      expect(
        _edit('1,250.50', '1,250.505', currency: Currency.usd),
        const AmountEdit('1,250.50', 8),
      );
      expect(
        _edit('12', '12..', currency: Currency.usd),
        const AmountEdit('12.', 3),
      );
    });

    test('SYP has no decimal point', () {
      expect(_edit('500', '500.'), const AmountEdit('500', 3));
    });
  });

  group('paste', () {
    test('a formatted or foreign amount keeps only the number', () {
      expect(_edit('', r'$1,250.50', currency: Currency.usd).text, '1,250.50');
      expect(_edit('', '١٢٥٠٠٠٠'), const AmountEdit('1,250,000', 9));
      expect(_edit('', '1 250 000 ل.س'), const AmountEdit('1,250,000', 9));
      expect(_edit('', 'abc'), const AmountEdit('', 0));
    });

    test('pasted in the middle: the cursor follows the pasted digits', () {
      // "1,000" with "23" pasted after the 1 → "123000".
      final e = _edit('1,000', '1230,000', cursor: 3);
      expect(e, const AmountEdit('1,230,000', 4));
    });
  });

  group('delete', () {
    test('backspace on a digit regroups and keeps the cursor on it', () {
      // "1,000,000" minus the last digit.
      expect(_edit('1,000,000', '1,000,00'), const AmountEdit('100,000', 7));
      // Delete the "1" at the start: no leading zeros are left.
      expect(
        _edit('1,000,000', ',000,000', cursor: 0),
        const AmountEdit('0', 0),
      );
      expect(_edit('1,005', ',005', cursor: 0), const AmountEdit('5', 0));
    });

    test('backspace over a separator deletes the digit before it', () {
      // Cursor after "1,": backspace removes the comma.
      expect(_edit('12,000', '12000', cursor: 2), const AmountEdit('1,000', 1));
      // Cursor after "1,234,": removes "4".
      expect(
        _edit('1,234,567', '1,234567', cursor: 5),
        const AmountEdit('123,567', 3),
      );
    });

    test('a leading zero before the point stays', () {
      expect(_edit('0', '0.', currency: Currency.usd).text, '0.');
      expect(_edit('', '007').text, '7');
    });

    test('everything deleted is empty', () {
      expect(_edit('5', ''), const AmountEdit('', 0));
    });
  });

  group('cursor in the middle', () {
    test('a digit typed mid-number stays left of the same digits', () {
      // "12,345" with "9" typed after "12," → "129345".
      expect(
        _edit('12,345', '12,9345', cursor: 4),
        const AmountEdit('129,345', 3),
      );
    });
  });

  test('whatever is typed parses back to the same Money', () {
    for (final (typed, currency, money) in [
      ('1000000', Currency.syp, const Money.syp(1000000)),
      ('1250.5', Currency.usd, const Money.usdCents(125050)),
      ('٥٠٠٠٠٠', Currency.syp, const Money.syp(500000)),
    ]) {
      final text = _edit('', typed, currency: currency).text;
      expect(AmountInput.parse(text, currency), Valid<Money?>(money));
    }
  });
}
