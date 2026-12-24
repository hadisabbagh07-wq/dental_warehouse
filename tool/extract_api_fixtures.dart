// Writes the Postman collection's example responses as JSON fixtures for
// the contract tests (ADR-0005):
//
//   dart run tool/extract_api_fixtures.dart <collection.json>
//
// One file per example, in test/fixtures/api/<folder>/:
// <request>__<example>.json
// holding {method, path, request_body, status, response}. Example tokens are
// replaced by `test-token` and passwords by `test-password`.
// Dashboard-only folders (reports, users) are skipped, except the requests in
// [keptRequests]. Re-run it when
// the backend sends a new collection.
import 'dart:convert';
import 'dart:io';

const outDir = 'test/fixtures/api';
const skippedFolders = {'12. Reports (super admin)', '13. Users (super admin)'};

/// Requests of a skipped folder that the app does use.
const keptRequests = {'Daily sales (all roles)'};

final _token = RegExp(r'\d+\|[A-Za-z0-9]{20,}');

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/extract_api_fixtures.dart <file>');
    exit(64);
  }
  final collection =
      jsonDecode(File(args.single).readAsStringSync()) as Map<String, Object?>;
  final dir = Directory(outDir);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  var count = 0;
  for (final folder
      in (collection['item']! as List<Object?>).cast<Map<String, Object?>>()) {
    final folderName = folder['name']! as String;
    for (final item
        in (folder['item']! as List<Object?>).cast<Map<String, Object?>>()) {
      final request = item['request']! as Map<String, Object?>;
      final url = request['url'];
      final raw = url is Map ? url['raw']! as String : url! as String;
      for (final example
          in (item['response']! as List<Object?>)
              .cast<Map<String, Object?>>()) {
        final body = example['body'] as String?;
        if (body == null || body.isEmpty) continue;
        final fixture = {
          'method': request['method'],
          'path': raw.replaceFirst('{{base_url}}', ''),
          'request_body': _scrub(_requestBody(request['body'])),
          'status': example['code'],
          'response': _scrub(jsonDecode(body)),
        };
        File(
            '$outDir/${slug(folderName)}/'
            '${slug(item['name']! as String)}__'
            '${slug(example['name']! as String)}.json',
          )
          ..createSync(recursive: true)
          ..writeAsStringSync(
            '${const JsonEncoder.withIndent('  ').convert(fixture)}\n',
          );
        count++;
      }
    }
  }
  stdout.writeln('Wrote $count fixtures to $outDir.');
}

Object? _requestBody(Object? body) {
  if (body is Map && body['mode'] == 'formdata') return _formFields(body);
  if (body is! Map || body['mode'] != 'raw') return null;
  final raw = (body['raw'] as String).replaceAllMapped(
    RegExp(r'\{\{(\w+)\}\}'),
    (m) => '"{{${m[1]}}}"',
  );
  try {
    return jsonDecode(raw);
  } on FormatException {
    return raw;
  }
}

/// The text fields of a multipart body, as strings (files are left out).
Map<String, String> _formFields(Map<Object?, Object?> body) => {
  for (final field
      in (body['formdata'] as List<Object?>? ?? const [])
          .cast<Map<String, Object?>>())
    if (field['type'] != 'file' && field['disabled'] != true)
      field['key']! as String: field['value'] as String? ?? '',
};

Object? _scrub(Object? json) => switch (json) {
  final Map<String, Object?> map => {
    for (final MapEntry(:key, :value) in map.entries)
      key: switch (key) {
        'token' when value is String => 'test-token',
        'password' when value is String => 'test-password',
        _ => _scrub(value),
      },
  },
  final List<Object?> list => [for (final e in list) _scrub(e)],
  final String s => s.replaceAll(_token, 'test-token'),
  _ => json,
};

/// `"07. Invoice (sale flow)"` → `07_invoice_sale_flow`. Non-ASCII is
/// dropped.
String slug(String name) => name
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');
