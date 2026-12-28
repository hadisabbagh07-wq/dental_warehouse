import 'package:dental_warehouse/core/logic/business/stock/stock_count.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StockCount.parse', () {
    test('a whole number, Arabic digits too; blank is nothing yet', () {
      expect(StockCount.parse(' 45 '), const Valid<int?>(45));
      expect(StockCount.parse('٤٥'), const Valid<int?>(45));
      expect(StockCount.parse('0'), const Valid<int?>(0));
      expect(StockCount.parse('  '), const Valid<int?>(null));
    });

    test('below zero has its own error', () {
      for (final text in ['-3', '−3', '-٣']) {
        expect(
          (StockCount.parse(text) as Invalid<int?>).errorsFor(
            StockCount.countField,
          ),
          [StockCountError.negative],
          reason: text,
        );
      }
    });

    test('anything else is not a count', () {
      for (final text in ['4.5', 'abc', '1234567890', '-']) {
        expect(
          (StockCount.parse(text) as Invalid<int?>).errorsFor(
            StockCount.countField,
          ),
          [StockCountError.invalid],
          reason: text,
        );
      }
    });
  });

  test('difference: what the server must add or take away', () {
    expect(StockCount.difference(counted: 45, current: 40), 5);
    expect(StockCount.difference(counted: 37, current: 40), -3);
    expect(StockCount.difference(counted: 40, current: 40), 0);
    // A stock already below zero can only be corrected upwards.
    expect(StockCount.difference(counted: 0, current: -2), 2);
  });

  group('StockReason.noteWith', () {
    test('a listed reason is its own note', () {
      expect(
        [
          for (final r in StockReason.values)
            if (r != StockReason.other) r.noteWith('ignored'),
        ],
        ['جرد', 'تالف', 'فقدان', 'تصحيح خطأ'],
      );
    });

    test('"أخرى" needs its own text', () {
      expect(StockReason.other.noteWith('  هدية لزبون '), 'هدية لزبون');
      expect(StockReason.other.noteWith('   '), isNull);
    });
  });
}
