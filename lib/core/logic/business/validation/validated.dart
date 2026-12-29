import 'package:meta/meta.dart';

/// The outcome of a local input check. Pure Dart, so business rules stay
/// free of the network layer; cubits turn [Invalid] into field errors.
@immutable
sealed class Validated<T> {
  const new();

  T? get valueOrNull => switch (this) {
    Valid(:final value) => value,
    Invalid() => null,
  };
}

final class Valid<T> extends Validated<T> {
  const new(this.value);

  final T value;

  @override
  bool operator ==(Object other) => other is Valid<T> && other.value == value;

  @override
  int get hashCode => Object.hash(Valid, value);
}

/// [fieldErrors] maps a field name to error codes (translated by the UI).
final class Invalid<T> extends Validated<T> {
  const new(this.fieldErrors);

  final Map<String, List<String>> fieldErrors;

  List<String> errorsFor(String field) => fieldErrors[field] ?? const [];

  @override
  bool operator ==(Object other) =>
      other is Invalid<T> && _same(other.fieldErrors, fieldErrors);

  @override
  int get hashCode => Object.hashAllUnordered(
    fieldErrors.entries.map((e) => Object.hash(e.key, Object.hashAll(e.value))),
  );

  @override
  String toString() => 'Invalid($fieldErrors)';
}

extension ValidatedErrors<T> on Validated<T> {
  /// Empty when valid.
  Map<String, List<String>> get errors => switch (this) {
    Invalid(:final fieldErrors) => fieldErrors,
    Valid() => const {},
  };
}

bool _same(Map<String, List<String>> a, Map<String, List<String>> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    final other = b[key];
    if (other == null || other.length != value.length) return false;
    for (var i = 0; i < value.length; i++) {
      if (other[i] != value[i]) return false;
    }
  }
  return true;
}
