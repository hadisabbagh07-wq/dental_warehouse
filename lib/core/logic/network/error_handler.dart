import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dio/dio.dart';

/// Thrown by model mappers when a response has the right shape but bad
/// values (for example a negative price). [ErrorHandler] turns it into an
/// [ApiErrorType.unknown] error, so invalid data never crashes the app.
final class InvalidDataException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'InvalidDataException($message)';
}

/// Maps anything a repo call can throw to an [ApiError]. Pure and tested.
abstract final class ErrorHandler {
  /// Runs [call] (the Retrofit call plus model mapping) and wraps the
  /// outcome. Use it in every `RepoImpl` method so no exception escapes.
  static Future<ApiResult<T>> guard<T>(Future<T> Function() call) async {
    try {
      return Success(await call());
    } on DioException catch (e) {
      return Failure(handle(e));
    } on InvalidDataException catch (e) {
      return Failure(ApiError(ApiErrorType.unknown, cause: e));
    } on FormatException catch (e) {
      return Failure(ApiError(ApiErrorType.unknown, cause: e));
      // A bad cast while parsing a malformed payload surfaces as TypeError;
      // it is bad server data, not an app bug, so it becomes an ApiError.
      // ignore: avoid_catching_errors
    } on TypeError catch (e) {
      return Failure(ApiError(ApiErrorType.unknown, cause: e));
    }
  }

  /// Maps a failed HTTP call.
  static ApiError handle(DioException e) => switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => const ApiError(ApiErrorType.timeout),
    DioExceptionType.connectionError => const ApiError(ApiErrorType.network),
    DioExceptionType.badResponse => _fromResponse(e.response),
    DioExceptionType.badCertificate ||
    DioExceptionType.cancel ||
    DioExceptionType.unknown => ApiError(
      ApiErrorType.unknown,
      cause: e.type.name,
    ),
  };

  static ApiError _fromResponse(Response<Object?>? response) {
    final status = response?.statusCode ?? 0;
    final body = response?.data;
    return switch (status) {
      401 => ApiError(ApiErrorType.unauthorized, statusCode: status),
      403 => ApiError(
        ApiErrorType.permission,
        statusCode: status,
        message: _message(body),
      ),
      404 => ApiError(
        ApiErrorType.notFound,
        statusCode: status,
        code: _code(body),
      ),
      409 => ApiError(
        ApiErrorType.conflict,
        statusCode: status,
        message: _message(body),
        code: _code(body),
      ),
      422 => ApiError(
        ApiErrorType.validation,
        statusCode: status,
        message: _message(body),
        fieldErrors: _fieldErrors(body),
        code: _code(body),
        fieldCodes: _fieldCodes(body),
      ),
      >= 500 && < 600 => ApiError(ApiErrorType.server, statusCode: status),
      _ => ApiError(ApiErrorType.unknown, statusCode: status),
    };
  }

  /// Laravel's `{ "message": "..." }`, if it is a non-empty string.
  static String? _message(Object? body) {
    if (body is! Map) return null;
    final message = body['message'];
    return message is String && message.isNotEmpty ? message : null;
  }

  /// Our `{ "code": "rate_changed" }`, if it is a non-empty string.
  static String? _code(Object? body) {
    if (body is! Map) return null;
    final code = body['code'];
    return code is String && code.isNotEmpty ? code : null;
  }

  /// Our `{ "error_codes": { field: "code" } }` (docs/api_contract.md).
  /// Anything malformed is dropped.
  static Map<String, String> _fieldCodes(Object? body) {
    if (body is! Map) return const {};
    final raw = body['error_codes'];
    if (raw is! Map) return const {};
    return {
      for (final MapEntry(:key, :value) in raw.entries)
        if (key is String && value is String && value.isNotEmpty) key: value,
    };
  }

  /// Laravel's `{ "errors": { field: [msg] } }`. Anything malformed is
  /// dropped rather than crashing.
  static Map<String, List<String>> _fieldErrors(Object? body) {
    if (body is! Map) return const {};
    final rawErrors = body['errors'];
    final fieldErrors = <String, List<String>>{};
    if (rawErrors is Map) {
      for (final MapEntry(:key, :value) in rawErrors.entries) {
        if (key is! String) continue;
        final messages = switch (value) {
          final List<Object?> list => list.whereType<String>().toList(),
          final String single => [single],
          _ => const <String>[],
        };
        if (messages.isNotEmpty) fieldErrors[key] = messages;
      }
    }
    return fieldErrors;
  }
}
