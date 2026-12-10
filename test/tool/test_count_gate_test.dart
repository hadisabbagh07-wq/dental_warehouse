import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/test_count_gate.dart';

String _done(int id, {bool hidden = false, bool skipped = false}) =>
    jsonEncode({
      'type': 'testDone',
      'testID': id,
      'result': 'success',
      'hidden': hidden,
      'skipped': skipped,
    });

void main() {
  group('executedTests', () {
    test('counts finished tests only', () {
      final lines = [
        jsonEncode({'type': 'start', 'protocolVersion': '0.1.1'}),
        jsonEncode({
          'type': 'testStart',
          'test': {'id': 1, 'name': 'a'},
        }),
        _done(1),
        _done(2),
        jsonEncode({'type': 'done', 'success': true}),
      ];
      expect(executedTests(lines), 2);
    });

    test('ignores hidden loading tests and skipped tests', () {
      final lines = [_done(1, hidden: true), _done(2, skipped: true), _done(3)];
      expect(executedTests(lines), 1);
    });

    test('ignores lines that are not JSON objects', () {
      expect(executedTests(['', 'not json', '[1,2]', _done(1)]), 1);
    });

    test('an empty report means zero tests ran', () {
      expect(executedTests(const []), 0);
    });
  });

  group('floorProblem', () {
    test('matching the floor passes', () {
      expect(floorProblem(executed: 1071, floor: 1071), isNull);
    });

    test('zero tests always fails', () {
      expect(floorProblem(executed: 0, floor: 1), 'no tests ran');
    });

    test('below the floor fails', () {
      expect(
        floorProblem(executed: 900, floor: 1071),
        contains('below the floor of 1071'),
      );
    });

    test('above the floor asks to raise it in the same commit', () {
      expect(
        floorProblem(executed: 1080, floor: 1071),
        contains('raise tool/test_count_floor.txt to 1080'),
      );
    });
  });
}
