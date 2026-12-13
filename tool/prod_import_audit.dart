// Proves dev-only code never ships in the prod build.
//
// Walks the import graph of this package from lib/main_prod.dart (imports,
// exports and parts inside lib/) and fails if it reaches a dev-only file.
// Saleh's rule (2026-12-09): the gallery route AND its code are excluded
// from prod. Run by tool/check.sh; tested by
// test/tool/prod_import_audit_test.dart.
import 'dart:io';

const packageName = 'dental_warehouse';

/// Folders under lib/ that only dev builds may import.
const devOnlyFolders = ['lib/features/gallery/'];

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Every file under lib/ reachable from [entry] (a path like
/// `lib/main_prod.dart`), as paths relative to the package root.
Set<String> reachableFrom(String entry, {String root = '.'}) {
  final seen = <String>{};
  final queue = [_normalize(entry)];
  while (queue.isNotEmpty) {
    final path = queue.removeLast();
    if (!seen.add(path)) continue;
    final file = File('$root/$path');
    if (!file.existsSync()) continue;
    for (final match in _directive.allMatches(file.readAsStringSync())) {
      final target = _resolve(path, match.group(1)!);
      if (target != null) queue.add(target);
    }
  }
  return seen;
}

/// Whether [path] is dev-only: inside [devOnlyFolders], or a `fake_*` file
/// (fake repos and fake data; CLAUDE.md section 3, ADR-0005).
bool isDevOnly(String path) =>
    devOnlyFolders.any(path.startsWith) ||
    path.substring(path.lastIndexOf('/') + 1).startsWith('fake_');

/// Dev-only files that [entry] reaches.
List<String> devOnlyReachedFrom(String entry, {String root = '.'}) =>
    reachableFrom(entry, root: root).where(isDevOnly).toList()..sort();

String? _resolve(String from, String uri) {
  const prefix = 'package:$packageName/';
  if (uri.startsWith(prefix)) return 'lib/${uri.substring(prefix.length)}';
  if (uri.contains(':')) return null; // dart:, other packages
  final dir = from.substring(0, from.lastIndexOf('/') + 1);
  return _normalize('$dir$uri');
}

String _normalize(String path) {
  final out = <String>[];
  for (final part in path.split('/')) {
    if (part == '..') {
      out.removeLast();
    } else if (part != '.' && part.isNotEmpty) {
      out.add(part);
    }
  }
  return out.join('/');
}

void main() {
  final leaks = devOnlyReachedFrom('lib/main_prod.dart');
  if (leaks.isEmpty) {
    final count = reachableFrom('lib/main_prod.dart').length;
    stdout.writeln(
      'Prod build reaches $count files under lib/, none dev-only.',
    );
    return;
  }
  stderr
    ..writeln('lib/main_prod.dart reaches dev-only code:')
    ..writeln(leaks.map((p) => '  $p').join('\n'));
  exit(1);
}
