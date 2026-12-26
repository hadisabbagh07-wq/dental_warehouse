import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('results compare by value, so a cubit emits a repeat only once', () {
    const busy = PrintFailed(PrintFailure.printerBusy);
    expect(const PrintDone(), const PrintDone());
    expect(busy, const PrintFailed(PrintFailure.printerBusy));
    expect(busy, isNot(const PrintFailed(PrintFailure.timeout)));
    expect(busy, isNot(const PrintDone()));
    expect(busy.toString(), 'PrintFailed(printerBusy)');
  });
}
