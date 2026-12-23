import 'package:json_annotation/json_annotation.dart';

/// Where decoding [json] failed and what was wrong, for the debug log:
/// `prices.first.usd: missing`, `stock_quantity: unexpected String`.
///
/// Never a value from the response, only field names and types. The field
/// is known when [error] comes from a model with
/// `@JsonSerializable(checked: true)`; otherwise only the kind of error is.
String describeDecodeError(Object error, Object? json) {
  if (error is! CheckedFromJsonException) return 'invalid data';
  final key = error.key;
  final parent = _pathOf(error.map as Object, json);
  final path = [?parent, ?key].where((p) => p.isNotEmpty).join('.');
  final Object? value = key == null ? null : error.map[key];
  final problem = value == null ? 'missing' : 'unexpected ${_typeOf(value)}';
  return path.isEmpty ? 'invalid data' : '$path: $problem';
}

/// The path of [target] (the very same object) inside [json]; empty for
/// [json] itself, null when it is not there.
String? _pathOf(Object target, Object? json) {
  if (identical(target, json)) return '';
  final children = switch (json) {
    final Map<Object?, Object?> map => [
      for (final e in map.entries) ('${e.key}', e.value),
    ],
    final List<Object?> list => [
      for (final (i, v) in list.indexed) ('[$i]', v),
    ],
    _ => const <(String, Object?)>[],
  };
  for (final (name, value) in children) {
    if (_pathOf(target, value) case final rest?) {
      return rest.isEmpty ? name : '$name.$rest';
    }
  }
  return null;
}

/// The JSON type, not the private Dart class name.
String _typeOf(Object value) => switch (value) {
  String() => 'String',
  bool() => 'bool',
  num() => 'number',
  List() => 'list',
  Map() => 'object',
  _ => 'value',
};
