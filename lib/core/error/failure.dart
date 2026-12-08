import 'package:meta/meta.dart';

/// Why an expected operation did not succeed.
///
/// Repositories and use cases return these inside `Err` (see ADR-0001);
/// they never throw them. Presentation maps each case to Arabic copy.
@immutable
sealed class Failure {
  const new();
}

enum NetworkFailureKind { noConnection, timeout, server }

/// The server could not be reached, timed out, or failed (5xx).
final class NetworkFailure extends Failure {
  const new([this.kind = NetworkFailureKind.noConnection]);

  final NetworkFailureKind kind;

  @override
  bool operator ==(Object other) =>
      other is NetworkFailure && other.kind == kind;

  @override
  int get hashCode => Object.hash(NetworkFailure, kind);

  @override
  String toString() => 'NetworkFailure(${kind.name})';
}

/// The session token is missing or expired (HTTP 401).
final class UnauthorizedFailure extends Failure {
  const new();

  @override
  bool operator ==(Object other) => other is UnauthorizedFailure;

  @override
  int get hashCode => (UnauthorizedFailure).hashCode;

  @override
  String toString() => 'UnauthorizedFailure()';
}

/// The input was rejected (HTTP 422 or local validation).
///
/// [fieldErrors] maps a field name to its messages, as Laravel sends them.
final class ValidationFailure extends Failure {
  const new({this.fieldErrors = const {}, this.message});

  final Map<String, List<String>> fieldErrors;

  /// Server message meant for the user, if any.
  final String? message;

  List<String> errorsFor(String field) => fieldErrors[field] ?? const [];

  @override
  bool operator ==(Object other) =>
      other is ValidationFailure &&
      other.message == message &&
      _sameFieldErrors(other.fieldErrors, fieldErrors);

  @override
  int get hashCode => Object.hash(
    message,
    Object.hashAllUnordered(
      fieldErrors.entries.map(
        (e) => Object.hash(e.key, Object.hashAll(e.value)),
      ),
    ),
  );

  @override
  String toString() => 'ValidationFailure($message, $fieldErrors)';
}

/// The requested resource does not exist (HTTP 404).
final class NotFoundFailure extends Failure {
  const new();

  @override
  bool operator ==(Object other) => other is NotFoundFailure;

  @override
  int get hashCode => (NotFoundFailure).hashCode;

  @override
  String toString() => 'NotFoundFailure()';
}

/// The user's role lacks the permission (HTTP 403 or a local guard).
final class PermissionFailure extends Failure {
  const new();

  @override
  bool operator ==(Object other) => other is PermissionFailure;

  @override
  int get hashCode => (PermissionFailure).hashCode;

  @override
  String toString() => 'PermissionFailure()';
}

/// Anything else, including malformed responses. [cause] is for logs only.
final class UnknownFailure extends Failure {
  const new([this.cause]);

  final Object? cause;

  @override
  bool operator ==(Object other) =>
      other is UnknownFailure && other.cause == cause;

  @override
  int get hashCode => Object.hash(UnknownFailure, cause);

  @override
  String toString() => 'UnknownFailure($cause)';
}

bool _sameFieldErrors(
  Map<String, List<String>> a,
  Map<String, List<String>> b,
) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    final other = b[entry.key];
    if (other == null || other.length != entry.value.length) return false;
    for (var i = 0; i < other.length; i++) {
      if (other[i] != entry.value[i]) return false;
    }
  }
  return true;
}
