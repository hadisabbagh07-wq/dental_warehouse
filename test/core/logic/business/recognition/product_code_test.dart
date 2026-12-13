import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('internal codes (DW- + 6 digits)', () {
    test('a printed label is internal', () {
      expect(ProductCode.parse('DW-000123'), const InternalProductCode(123));
    });

    test('lower case and spaces around are accepted', () {
      expect(ProductCode.parse('  dw-000123 '), const InternalProductCode(123));
    });

    test('value is the canonical label text', () {
      expect(const InternalProductCode(7).value, 'DW-000007');
      expect(const InternalProductCode(999999).value, 'DW-999999');
    });

    test('DW- with the wrong number of digits is invalid', () {
      for (final raw in ['DW-123', 'DW-0001234', 'DW-00012A', 'DW-']) {
        expect(
          ProductCode.parse(raw),
          InvalidProductCode(raw.trim(), InvalidCodeReason.badInternal),
          reason: raw,
        );
      }
    });

    test('DW-000000 is not a product number', () {
      expect(
        ProductCode.parse('DW-000000'),
        const InvalidProductCode('DW-000000', InvalidCodeReason.badInternal),
      );
    });
  });

  group('manufacturer barcodes (GS1 check digit)', () {
    test('a valid EAN-13 stays as is', () {
      expect(
        ProductCode.parse('4006381333931'),
        const EanProductCode('4006381333931'),
      );
    });

    test('a valid EAN-8 stays as is', () {
      expect(ProductCode.parse('96385074'), const EanProductCode('96385074'));
    });

    test('a valid UPC-A becomes its EAN-13 form', () {
      expect(
        ProductCode.parse('036000291452'),
        const EanProductCode('0036000291452'),
      );
    });

    test('a GTIN-14 with a leading 0 becomes its EAN-13 form', () {
      expect(
        ProductCode.parse('04006381333931'),
        const EanProductCode('4006381333931'),
      );
    });

    test('a GTIN-14 with a packaging digit stays 14 digits', () {
      expect(
        ProductCode.parse('14006381333938'),
        const EanProductCode('14006381333938'),
      );
    });

    test('a wrong check digit is invalid, not unknown', () {
      expect(
        ProductCode.parse('4006381333932'),
        const InvalidProductCode(
          '4006381333932',
          InvalidCodeReason.badChecksum,
        ),
      );
      expect(
        ProductCode.parse('036000291453'),
        const InvalidProductCode('036000291453', InvalidCodeReason.badChecksum),
      );
    });

    test('8 digits that fail EAN-8 may be UPC-E, so they pass as other', () {
      expect(ProductCode.parse('01234566'), const OtherProductCode('01234566'));
    });
  });

  group('GS1 DataMatrix / UDI on dental packaging', () {
    test('the GTIN after AI (01) is used, lots and dates ignored', () {
      // 01 GTIN-14, 17 expiry, then FNC1 (GS) and 10 lot.
      expect(
        ProductCode.parse('010400638133393117271231\u001d10LOT42'),
        const EanProductCode('4006381333931'),
      );
    });

    test('the human-readable form with brackets works too', () {
      expect(
        ProductCode.parse('(01)04006381333931(17)271231(10)LOT42'),
        const EanProductCode('4006381333931'),
      );
    });

    test('a GS1 symbol with a bad GTIN check digit is invalid', () {
      expect(
        ProductCode.parse('0104006381333932'),
        const InvalidProductCode(
          '04006381333932',
          InvalidCodeReason.badChecksum,
        ),
      );
    });
  });

  group('everything else', () {
    test('other Code 128 / QR text passes through trimmed', () {
      expect(
        ProductCode.parse(' REF 6020 '),
        const OtherProductCode('REF 6020'),
      );
    });

    test('digits of other lengths are other', () {
      expect(ProductCode.parse('12345'), const OtherProductCode('12345'));
    });

    test('blank is invalid', () {
      expect(
        ProductCode.parse('   '),
        const InvalidProductCode('', InvalidCodeReason.empty),
      );
    });
  });

  test('gs1CheckDigitOk', () {
    expect(gs1CheckDigitOk('4006381333931'), isTrue);
    expect(gs1CheckDigitOk('4006381333930'), isFalse);
    expect(gs1CheckDigitOk('96385074'), isTrue);
    expect(gs1CheckDigitOk('1'), isFalse);
    expect(gs1CheckDigitOk('40063813339A1'), isFalse);
  });

  test('labelFor makes the code the dashboard prints', () {
    expect(InternalProductCode.labelFor(123), 'DW-000123');
    expect(() => InternalProductCode.labelFor(0), throwsArgumentError);
    expect(() => InternalProductCode.labelFor(1000000), throwsArgumentError);
  });

  test('codes compare, hash and print by value', () {
    final codes = <ProductCode>[
      const InternalProductCode(5),
      const EanProductCode('4006381333931'),
      const OtherProductCode('REF 1'),
      const InvalidProductCode('DW-1', InvalidCodeReason.badInternal),
    ];
    for (final c in codes) {
      expect(
        ProductCode.parse(c.value) == c || c is InvalidProductCode,
        isTrue,
      );
      expect(c.hashCode, ProductCode.parse(c.value).hashCode);
      expect(c.toString(), contains(c.value));
    }
    expect(
      const InvalidProductCode('DW-1', InvalidCodeReason.badInternal).value,
      'DW-1',
    );
  });
}
