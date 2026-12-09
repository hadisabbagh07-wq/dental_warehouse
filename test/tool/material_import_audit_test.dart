import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/material_import_audit.dart';

void main() {
  group('packageLib', () {
    final configDir = Uri.parse('file:///repo/.dart_tool/');

    test('resolves a rootUri without a trailing slash (the PR 6 bug)', () {
      expect(
        packageLib(configDir, 'file:///cache/nested-1.0.0', 'lib/'),
        Uri.parse('file:///cache/nested-1.0.0/lib/'),
      );
    });

    test('resolves a relative rootUri like the app itself', () {
      expect(
        packageLib(configDir, '../', 'lib/'),
        Uri.parse('file:///repo/lib/'),
      );
    });
  });

  group('importsMaterial', () {
    late Directory lib;
    setUp(() => lib = Directory.systemTemp.createTempSync('audit_lib'));
    tearDown(() => lib.deleteSync(recursive: true));

    test('catches a package that imports flutter/material.dart', () {
      File('${lib.path}/src/w.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync("import 'package:flutter/material.dart';\n");
      expect(importsMaterial(lib), isTrue);
    });

    test('catches an export too', () {
      File(
        '${lib.path}/a.dart',
      ).writeAsStringSync("export 'package:flutter/material.dart' show Icons;");
      expect(importsMaterial(lib), isTrue);
    });

    test('passes widgets-only packages', () {
      File('${lib.path}/a.dart')
          .writeAsStringSync("import 'package:flutter/widgets.dart';\n");
      expect(importsMaterial(lib), isFalse);
    });
  });

  test('shippedPackages skips dev and test-only packages', () {
    final shipped = shippedPackages({
      'root': 'app',
      'packages': [
        {
          'name': 'app',
          'directDependencies': ['flutter_bloc'],
          'devDependencies': ['flutter_test'],
          'dependencies': ['flutter_bloc', 'flutter_test'],
        },
        {
          'name': 'flutter_bloc',
          'dependencies': ['provider'],
        },
        {
          'name': 'provider',
          'dependencies': ['nested'],
        },
        {'name': 'nested', 'dependencies': <String>[]},
        {
          'name': 'flutter_test',
          'dependencies': ['leak_tracker_flutter_testing'],
        },
        {'name': 'leak_tracker_flutter_testing', 'dependencies': <String>[]},
      ],
    });
    expect(shipped, {'flutter_bloc', 'provider', 'nested'});
  });
}
