// Lists dependencies that still import package:flutter/material.dart.
//
// Saleh's standing rule: every package added must be checked for this
// import; if one uses it, the app must wrap its tree in the official
// MaterialUiCompatibilityBridge. Run by tool/check.sh after `pub get`.
//
// Exit codes: 0 = no package imports it, or the bridge is installed;
// 1 = a package imports it and lib/app/app.dart has no bridge.
import 'dart:convert';
import 'dart:io';

void main() {
  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) {
    stderr.writeln('Run flutter pub get first.');
    exit(2);
  }
  final json = jsonDecode(config.readAsStringSync()) as Map<String, Object?>;
  final packages = (json['packages']! as List).cast<Map<String, Object?>>();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  final pattern = RegExp(
    r'''^\s*(import|export)\s+['"]package:flutter/material\.dart['"]''',
    multiLine: true,
  );

  final offenders = <String>[];
  for (final package in packages) {
    final name = package['name']! as String;
    if (name == 'dental_warehouse') continue;
    final root = config.parent.uri.resolve(package['rootUri']! as String);
    final rootPath = root.toFilePath();
    // Packages shipped inside the Flutter SDK are Flutter's own concern.
    if (flutterRoot != null && rootPath.startsWith(flutterRoot)) continue;
    if (rootPath.contains('/packages/flutter')) continue;
    final lib = Directory.fromUri(
      root.resolve('${package['packageUri'] ?? 'lib/'}'),
    );
    if (!lib.existsSync()) continue;
    final hit = lib
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .any((f) => pattern.hasMatch(f.readAsStringSync()));
    if (hit) offenders.add(name);
  }

  if (offenders.isEmpty) {
    stdout.writeln('No dependency imports package:flutter/material.dart.');
    return;
  }
  final bridged = File('lib/app/app.dart')
      .readAsStringSync()
      .contains('MaterialUiCompatibilityBridge');
  stdout.writeln(
    'Dependencies importing package:flutter/material.dart: '
    '${offenders.join(', ')}',
  );
  if (bridged) {
    stdout.writeln('MaterialUiCompatibilityBridge is installed in app.dart.');
    return;
  }
  stderr.writeln(
    'Wrap MaterialApp.builder in MaterialUiCompatibilityBridge and record '
    'the package in an ADR (see docs/adr/0003).',
  );
  exit(1);
}
