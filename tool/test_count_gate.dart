// Proves CI really ran the whole test suite.
//
// Saleh's rule (2026-12-10): CI once skipped every test while printing
// PASS (a SIGPIPE in check.sh). This gate reads the JSON report that
// `flutter test --file-reporter json:<path>` writes, counts the tests that
// actually ran, and compares the count with tool/test_count_floor.txt:
//   * fewer than the floor -> fail (tests were skipped, lost or deleted);
//   * more than the floor  -> fail until the floor is raised in the same
//     commit that adds the tests, so the floor always tracks the suite.
// Run by tool/check.sh; tested by test/tool/test_count_gate_test.dart.
import 'dart:convert';
import 'dart:io';

/// Number of tests that ran in a `flutter test` JSON report.
///
/// Counts `testDone` events that are neither hidden (the per-file
/// "loading" pseudo-tests) nor skipped. Lines that are not JSON objects are
/// ignored.
int executedTests(Iterable<String> reportLines) {
  var count = 0;
  for (final line in reportLines) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    if (event is! Map<String, Object?>) continue;
    if (event['type'] != 'testDone') continue;
    if (event['hidden'] == true || event['skipped'] == true) continue;
    count++;
  }
  return count;
}

/// Why [executed] tests do not match [floor], or null when they match.
String? floorProblem({required int executed, required int floor}) {
  if (executed == 0) return 'no tests ran';
  if (executed < floor) {
    return '$executed tests ran, below the floor of $floor: '
        'tests were skipped, lost or deleted';
  }
  if (executed > floor) {
    return '$executed tests ran, above the floor of $floor: '
        'raise tool/test_count_floor.txt to $executed in this commit';
  }
  return null;
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/test_count_gate.dart <report.json> <floor.txt>',
    );
    exit(2);
  }
  final report = File(args[0]);
  final floorFile = File(args[1]);
  if (!report.existsSync()) {
    stderr.writeln('No test report at ${args[0]}: no tests ran.');
    exit(1);
  }
  final floor = int.tryParse(
    floorFile.existsSync() ? floorFile.readAsStringSync().trim() : '',
  );
  if (floor == null || floor <= 0) {
    stderr.writeln('${args[1]} must hold one positive whole number.');
    exit(1);
  }
  final executed = executedTests(report.readAsLinesSync());
  final problem = floorProblem(executed: executed, floor: floor);
  if (problem != null) {
    stderr.writeln(problem);
    exit(1);
  }
  stdout.writeln('$executed tests ran (floor $floor).');
}
