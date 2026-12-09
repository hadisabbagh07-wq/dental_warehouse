// Lists shipped dependencies that still import package:flutter/material.dart.
//
// Saleh's standing rule: every package added must be checked for this
// import; if one uses it, the app must wrap its tree in the official
// MaterialUiCompatibilityBridge. Run by tool/check.sh after `pub get`;
// tested by test/tool/material_import_audit_test.dart.
//
// Only packages that ship in the app are scanned: the closure of the
// non-dev dependencies (dev and test-only packages never reach a device).
// material_ui / cupertino_ui are the decoupled libraries themselves, and
// packages inside the Flutter SDK are Flutter's own concern.
//
// Exit codes: 0 = no shipped package imports it, or the bridge is
// installed; 1 = a package imports it and the app has no bridge;
// 2 = setup problem.
import 'dart:convert';
import 'dart:io';

const rootPackage = 'dental_warehouse';

/// The decoupled Material / Cupertino libraries: they provide the API.
const providers = {'material_ui', 'cupertino_ui'};

/// Where the app's root widget lives (the bridge goes in its builder).
const appFiles = ['lib/core/app.dart', 'lib/app/app.dart'];

final materialImport = RegExp(
  r'''^\s*(import|export)\s+['"]package:flutter/material\.dart['"]''',
  multiLine: true,
);

/// Packages that ship in the app: everything reachable from the root
/// package's direct (non-dev) dependencies, read from `dart pub deps --json`.
Set<String> shippedPackages(Map<String, Object?> depsJson) {
  final packages = {
    for (final p
        in (depsJson['packages']! as List).cast<Map<String, Object?>>())
      p['name']! as String: p,
  };
  final root = packages[depsJson['root']! as String]!;
  final queue = [...(root['directDependencies']! as List).cast<String>()];
  final shipped = <String>{};
  while (queue.isNotEmpty) {
    final name = queue.removeLast();
    if (!shipped.add(name)) continue;
    final deps = packages[name]?['dependencies'] as List? ?? const [];
    queue.addAll(deps.cast<String>());
  }
  return shipped;
}

/// The `lib/` folder of a package entry in package_config.json. A rootUri
/// has no trailing slash, so add one before resolving (the bug that made
/// the first version of this audit scan nothing).
Uri packageLib(Uri configDir, String rootUri, String? packageUri) {
  final root = configDir.resolve(rootUri.endsWith('/') ? rootUri : '$rootUri/');
  return root.resolve(packageUri ?? 'lib/');
}

/// Whether any Dart file under [lib] imports or exports material.dart.
bool importsMaterial(Directory lib) =>
    lib.existsSync() &&
    lib
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .any((f) => materialImport.hasMatch(f.readAsStringSync()));

void main() {
  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) {
    stderr.writeln('Run flutter pub get first.');
    exit(2);
  }
  final deps = Process.runSync('dart', ['pub', 'deps', '--json']);
  if (deps.exitCode != 0) {
    stderr.writeln('dart pub deps failed:\n${deps.stderr}');
    exit(2);
  }
  final shipped = shippedPackages(
    jsonDecode(deps.stdout as String) as Map<String, Object?>,
  );
  final json = jsonDecode(config.readAsStringSync()) as Map<String, Object?>;
  final entries = (json['packages']! as List).cast<Map<String, Object?>>();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];

  final offenders = <String>[];
  var scanned = 0;
  for (final package in entries) {
    final name = package['name']! as String;
    if (name == rootPackage || providers.contains(name)) continue;
    if (!shipped.contains(name)) continue;
    final lib = packageLib(
      config.parent.uri,
      package['rootUri']! as String,
      package['packageUri'] as String?,
    );
    final libPath = lib.toFilePath();
    if (flutterRoot != null && libPath.startsWith(flutterRoot)) continue;
    if (libPath.contains('/packages/flutter')) continue;
    scanned++;
    if (importsMaterial(Directory.fromUri(lib))) offenders.add(name);
  }

  if (scanned == 0) {
    stderr.writeln('Scanned no packages: the audit itself is broken.');
    exit(2);
  }
  if (offenders.isEmpty) {
    stdout.writeln(
      'Scanned $scanned shipped packages; none imports '
      'package:flutter/material.dart.',
    );
    return;
  }
  final bridged = appFiles
      .map(File.new)
      .any(
        (f) =>
            f.existsSync() &&
            f.readAsStringSync().contains('MaterialUiCompatibilityBridge('),
      );
  stdout.writeln(
    'Scanned $scanned shipped packages. Importing '
    'package:flutter/material.dart: ${offenders.join(', ')}',
  );
  if (bridged) {
    stdout.writeln('MaterialUiCompatibilityBridge is installed in the app.');
    return;
  }
  stderr.writeln(
    'Wrap MaterialApp.builder in MaterialUiCompatibilityBridge and record '
    'the package in an ADR (see docs/adr/0004).',
  );
  exit(1);
}
