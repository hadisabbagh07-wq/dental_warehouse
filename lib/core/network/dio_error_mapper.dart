import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/network/api_exception.dart';
import 'package:dio/dio.dart';

/// Maps a failed HTTP call to a [Failure]. Pure and tested.
Failure mapDioException(DioException e) {
  final error = e.error;
  if (error is ApiException) return error.failure;

  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const NetworkFailure(NetworkFailureKind.timeout);
    case DioExceptionType.connectionError:
      return const NetworkFailure();
    case DioExceptionType.badResponse:
      return _fromResponse(e.response);
    case DioExceptionType.badCertificate:
    case DioExceptionType.cancel:
    case DioExceptionType.unknown:
      return UnknownFailure(e.type.name);
  }
}

Failure _fromResponse(Response<Object?>? response) {
  final status = response?.statusCode ?? 0;
  return switch (status) {
    401 => const UnauthorizedFailure(),
    403 => const PermissionFailure(),
    404 => const NotFoundFailure(),
    422 => _validation(response?.data),
    >= 500 && < 600 => const NetworkFailure(NetworkFailureKind.server),
    _ => UnknownFailure('HTTP $status'),
  };
}

/// Reads Laravel's `{ "message": ..., "errors": { field: [msg] } }`.
/// Anything malformed is dropped rather than crashing.
ValidationFailure _validation(Object? body) {
  if (body is! Map) return const ValidationFailure();
  final message = body['message'];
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
  return ValidationFailure(
    fieldErrors: fieldErrors,
    message: message is String && message.isNotEmpty ? message : null,
  );
}
