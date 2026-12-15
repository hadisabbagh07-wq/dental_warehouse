import 'package:meta/meta.dart';

/// The outcome of every repo call (CLAUDE.md v2 section 3). Repos never
/// throw; handle it with an exhaustive `switch`:
///
/// ```dart
/// switch (await repo.login(request)) {
///   case Success(:final data): ...
///   case Failure(:final error): ...
/// }
/// ```
///
/// Replaces ADR-0001's `Result` / `Failure` (ADR-0004).
@immutable
sealed class ApiResult<T> {
  const new();

  bool get isSuccess => this is Success<T>;

  T? get dataOrNull => switch (this) {
    Success(:final data) => data,
    Failure() => null,
  };

  ApiError? get errorOrNull => switch (this) {
    Success() => null,
    Failure(:final error) => error,
  };

  R when<R>({
    required R Function(T data) success,
    required R Function(ApiError error) failure,
  }) => switch (this) {
    Success(:final data) => success(data),
    Failure(:final error) => failure(error),
  };

  ApiResult<R> map<R>(R Function(T data) transform) => switch (this) {
    Success(:final data) => Success(transform(data)),
    Failure(:final error) => Failure(error),
  };
}

final class Success<T> extends ApiResult<T> {
  const new(this.data);

  final T data;

  @override
  bool operator ==(Object other) => other is Success<T> && other.data == data;

  @override
  int get hashCode => Object.hash(Success, data);

  @override
  String toString() => 'Success($data)';
}

final class Failure<T> extends ApiResult<T> {
  const new(this.error);

  final ApiError error;

  @override
  bool operator ==(Object other) => other is Failure<T> && other.error == error;

  @override
  int get hashCode => Object.hash(Failure, error);

  @override
  String toString() => 'Failure($error)';
}

/// What went wrong, typed so no code ever compares message strings.
enum ApiErrorType {
  /// No connection (or the device is offline).
  network,

  /// Connect, send or receive timed out.
  timeout,

  /// The server failed (5xx).
  server,

  /// Missing or expired token (401).
  unauthorized,

  /// Input rejected (422 or local validation); see [ApiError.fieldErrors].
  validation,

  /// The resource does not exist (404).
  notFound,

  /// The user's role lacks the permission (403 or a local guard).
  permission,

  /// The request clashes with the server's current state (409), for
  /// example `rate_changed`; see [ApiError.code].
  conflict,

  /// Too many requests (429, `too_many_requests`); the login allows 5 a
  /// minute.
  rateLimited,

  /// Anything else, including invalid response data.
  unknown,
}

/// A failed call. [message] is a server message meant for the user, if
/// any; [fieldErrors] maps a field to its messages, as Laravel sends them;
/// [code] is the server's machine-readable reason (`data.error_code`, for
/// example `invalid_credentials`) and
/// [fieldCodes] maps a field to its reason (`lines.0.quantity` →
/// `insufficient_stock`): code compares these, never messages. [cause] is
/// for logs only and never shown or compared.
@immutable
final class ApiError {
  const new(
    this.type, {
    this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.code,
    this.fieldCodes = const {},
    this.cause,
  });

  final ApiErrorType type;
  final String? message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;
  final String? code;
  final Map<String, String> fieldCodes;
  final Object? cause;

  List<String> errorsFor(String field) => fieldErrors[field] ?? const [];

  @override
  bool operator ==(Object other) =>
      other is ApiError &&
      other.type == type &&
      other.message == message &&
      other.statusCode == statusCode &&
      other.code == code &&
      _sameFieldErrors(other.fieldErrors, fieldErrors) &&
      _sameFieldCodes(other.fieldCodes, fieldCodes);

  @override
  int get hashCode => Object.hash(
    type,
    message,
    statusCode,
    code,
    Object.hashAllUnordered(
      fieldErrors.entries.map(
        (e) => Object.hash(e.key, Object.hashAll(e.value)),
      ),
    ),
    Object.hashAllUnordered(
      fieldCodes.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'ApiError(${type.name}, $statusCode, $code, $message, $fieldErrors, '
      '$fieldCodes)';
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

bool _sameFieldCodes(Map<String, String> a, Map<String, String> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
