import 'package:dental_warehouse/core/logic/business/invoice/invoice_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a whole invoice number, trimmed and upper case', () {
    expect(invoiceNumberIn('INV-202612-00013'), 'INV-202612-00013');
    expect(invoiceNumberIn('  inv-202612-00013 '), 'INV-202612-00013');
  });

  test('anything else is not a number lookup', () {
    for (final text in [
      '',
      'ليلى',
      'INV-202612',
      '00013',
      'INV-202612-0013',
      'INV-202612-000130',
      'X INV-202612-00013',
    ]) {
      expect(invoiceNumberIn(text), isNull, reason: text);
    }
  });
}
