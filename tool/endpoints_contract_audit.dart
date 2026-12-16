// Proves every API path the app calls is written down in the contract.
//
// Saleh's rule (2026-12-14): every path in EndPoints
// (lib/core/constants/server/end_points.dart) must appear in
// docs/api_contract.md. Placeholder names may differ (`{id}` in the code,
// `{invoice_number}` in the doc): both sides compare with `{}`.
// Run by tool/check.sh; tested by test/tool/endpoints_contract_audit_test.dart.
import 'dart:io';

final _constPath = RegExp(r"static const (\w+) = '(/[^']*)';");
final _placeholder = RegExp(r'\{[^}]*\}');
final _docPath = RegExp(r'(/[A-Za-z0-9_\-/{}]+)');

/// `/invoices/{id}/items/{item}` → `/invoices/{}/items/{}`.
String normalizePath(String path) => path.replaceAll(_placeholder, '{}');

/// The paths declared as `static const x = '/…';` in [endPointsSource],
/// by constant name.
Map<String, String> endPointPaths(String endPointsSource) => {
  for (final m in _constPath.allMatches(endPointsSource)) m[1]!: m[2]!,
};

/// The EndPoints constants whose path is missing from [contract], as
/// `name (path)`, sorted.
List<String> missingFromContract(String endPointsSource, String contract) {
  final documented = {
    for (final m in _docPath.allMatches(contract)) normalizePath(m[1]!),
  };
  return [
    for (final MapEntry(key: name, value: path) in endPointPaths(
      endPointsSource,
    ).entries)
      if (!documented.contains(normalizePath(path))) '$name ($path)',
  ]..sort();
}

void main() {
  final source = File('lib/core/constants/server/end_points.dart')
      .readAsStringSync();
  final contract = File('docs/api_contract.md').readAsStringSync();
  if (endPointPaths(source).isEmpty) {
    stderr.writeln('No paths found in EndPoints: the audit cannot run.');
    exit(1);
  }
  final missing = missingFromContract(source, contract);
  if (missing.isEmpty) return;
  stderr
    ..writeln('EndPoints paths missing from docs/api_contract.md:')
    ..writeln(missing.map((m) => '  $m').join('\n'));
  exit(1);
}
