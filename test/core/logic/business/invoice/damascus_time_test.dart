import 'package:dental_warehouse/core/logic/business/invoice/damascus_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  (int, int, int) dayHourMinute(DateTime t) => (t.day, t.hour, t.minute);

  test('a UTC time shows three hours later, winter and summer', () {
    expect(dayHourMinute(damascusTime(DateTime.utc(2026, 12, 9, 10, 15))), (
      9,
      13,
      15,
    ));
    expect(dayHourMinute(damascusTime(DateTime.utc(2026, 7, 1, 10, 15))), (
      1,
      13,
      15,
    ));
  });

  test('a late UTC evening is already the next day', () {
    expect(dayHourMinute(damascusTime(DateTime.utc(2026, 12, 9, 22, 30))), (
      10,
      1,
      30,
    ));
  });

  test("the phone's own time zone does not matter", () {
    final utc = DateTime.utc(2026, 12, 9, 10, 15);
    expect(damascusTime(utc.toLocal()), damascusTime(utc));
  });
}
