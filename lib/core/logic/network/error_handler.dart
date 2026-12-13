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
      // json_serializable throws ArgumentError for an enum value the app does
      // not know (`@JsonEnum`); that is bad server data too.
      // ignore: avoid_catching_errors
    } on ArgumentError catch (e) {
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

  /// Every non-2xx body is the same envelope (docs/api_contract.md):
  /// `{success: false, code, message, data: {error_code, errors?}}`. The
  /// type comes from the HTTP status; [ApiError.code] is `data.error_code`
  /// and [ApiError.fieldErrors] is `data.errors`.
  static ApiError _fromResponse(Response<Object?>? response) {
    final status = response?.statusCode ?? 0;
    final body = response?.data;
    return ApiError(
      typeForStatus(status),
      statusCode: status,
      message: _message(body),
      code: _code(body),
      fieldErrors: _fieldErrors(body),
      fieldCodes: _fieldCodes(body),
    );
  }

  /// The [ApiErrorType] of an HTTP status.
  static ApiErrorType typeForStatus(int status) => switch (status) {
    401 => ApiErrorType.unauthorized,
    403 => ApiErrorType.permission,
    404 => ApiErrorType.notFound,
    409 => ApiErrorType.conflict,
    422 => ApiErrorType.validation,
    429 => ApiErrorType.rateLimited,
    >= 500 && < 600 => ApiErrorType.server,
    _ => ApiErrorType.unknown,
  };

  /// The envelope's `message`, if it is a non-empty string.
  static String? _message(Object? body) {
    if (body is! Map) return null;
    final message = body['message'];
    return message is String && message.isNotEmpty ? message : null;
  }

  /// The envelope's `data`, if it is a map.
  static Map<Object?, Object?>? _data(Object? body) =>
      body is Map && body['data'] is Map
      ? body['data'] as Map<Object?, Object?>
      : null;

  /// `data.error_code`. Until PR 43 removes the old contract, a top-level
  /// string `code` (the fake servers of the old contract) is read too; the
  /// new envelope's top-level `code` is the HTTP status, an int, so it is
  /// never mistaken for a reason.
  static String? _code(Object? body) {
    final code =
        _data(body)?['error_code'] ?? (body is Map ? body['code'] : null);
    return code is String && code.isNotEmpty ? code : null;
  }

  /// The old contract's `{ "error_codes": { field: "code" } }`, removed with
  /// the old invoice flow (PR 43). The new envelope has none.
  static Map<String, String> _fieldCodes(Object? body) {
    if (body is! Map) return const {};
    final raw = body['error_codes'];
    if (raw is! Map) return const {};
    return {
      for (final MapEntry(:key, :value) in raw.entries)
        if (key is String && value is String && value.isNotEmpty) key: value,
    };
  }

  /// `data.errors` (`{ field: [msg] }`); a top-level `errors` of the old
  /// contract is read until PR 43. Anything malformed is dropped rather than
  /// crashing.
  static Map<String, List<String>> _fieldErrors(Object? body) {
    if (body is! Map) return const {};
    final rawErrors = _data(body)?['errors'] ?? body['errors'];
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
