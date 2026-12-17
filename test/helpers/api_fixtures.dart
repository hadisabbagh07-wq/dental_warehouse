import 'dart:convert';
import 'dart:io';

/// One example of the backend's Postman collection
/// (tool/extract_api_fixtures.dart): the request and the response.
typedef ApiFixture = ({
  String name,
  String method,
  String path,
  Object? requestBody,
  int status,
  Map<String, Object?> response,
});

const _root = 'test/fixtures/api';

/// The fixture `test/fixtures/api/<name>.json`, for example
/// `07_customers/show_customer__success_200`.
ApiFixture apiFixture(String name) => _read(File('$_root/$name.json'), name);

/// The response body of [apiFixture].
Map<String, Object?> apiResponse(String name) => apiFixture(name).response;

/// The `data` of [apiResponse].
Object? apiData(String name) => apiResponse(name)['data'];

/// Every fixture, or those of one [folder] (`15_error_codes_reference`).
List<ApiFixture> allApiFixtures({String? folder}) {
  final dir = Directory(folder == null ? _root : '$_root/$folder');
  final files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final f in files)
      _read(f, f.path.substring(_root.length + 1, f.path.length - 5)),
  ];
}

ApiFixture _read(File file, String name) {
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return (
    name: name,
    method: json['method']! as String,
    path: json['path']! as String,
    requestBody: json['request_body'],
    status: json['status']! as int,
    response: json['response']! as Map<String, Object?>,
  );
}
