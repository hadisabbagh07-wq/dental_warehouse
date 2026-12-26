import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DLE EOT 2: cover, paper, ready', () {
    expect(PrinterStatus.offline(0x12), PrinterProblem.ok);
    expect(PrinterStatus.offline(0x16), PrinterProblem.coverOpen);
    expect(PrinterStatus.offline(0x32), PrinterProblem.outOfPaper);
    // An open cover also reports no paper: the cover comes first.
    expect(PrinterStatus.offline(0x36), PrinterProblem.coverOpen);
    // Fed by the button: nothing is wrong.
    expect(PrinterStatus.offline(0x1A), PrinterProblem.ok);
  });

  test('DLE EOT 4: no paper is a problem, almost none is not', () {
    expect(PrinterStatus.paper(0x12), PrinterProblem.ok);
    expect(PrinterStatus.paper(0x1E), PrinterProblem.ok);
    expect(PrinterStatus.paper(0x72), PrinterProblem.outOfPaper);
  });

  test('a byte that is no status answer says nothing', () {
    for (final byte in [0x00, 0xFF, 0x41, 0x13]) {
      expect(PrinterStatus.offline(byte), isNull);
      expect(PrinterStatus.paper(byte), isNull);
    }
  });

  test('USB port status: bit 5 is "no paper"; not supported is ok', () {
    expect(PrinterStatus.usbPort(0x18), PrinterProblem.ok);
    expect(PrinterStatus.usbPort(0x38), PrinterProblem.outOfPaper);
    expect(PrinterStatus.usbPort(0), PrinterProblem.ok);
    expect(PrinterStatus.usbPort(-1), PrinterProblem.ok);
  });
}
