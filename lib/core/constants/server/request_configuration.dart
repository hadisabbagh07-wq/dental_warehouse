import 'dart:async';

import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/logic/interceptors/safe_log_interceptor.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';

/// Builds the app's single [Dio] instance (CLAUDE.md v2 section 5).
abstract final class RequestConfiguration {
  static const connectTimeout = Duration(seconds: 15);
  static const sendTimeout = Duration(seconds: 30);
  static const receiveTimeout = Duration(seconds: 30);

  /// Interceptor order: [AppInterceptor] (auth, locale, offline, 401), then
  /// [RetryInterceptor] (GET, and POST with an idempotency key), then safe
  /// logging (dev only). Repos map failures with `ErrorHandler.guard`.
  static Dio createDio({
    required AppConfig config,
    required TokenService tokens,
    void Function(String line)? log,
    HttpClientAdapter? adapter,
    void Function()? onUnauthorized,
    ConnectivityCheck? isOnline,
    Duration retryBackoff = RetryInterceptor.defaultBackoff,
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: connectTimeout,
        sendTimeout: sendTimeout,
        receiveTimeout: receiveTimeout,
        headers: const {'Accept': 'application/json'},
      ),
    );
    if (adapter != null) dio.httpClientAdapter = adapter;
    dio.interceptors
      ..add(
        AppInterceptor(
          tokens,
          onUnauthorized: onUnauthorized,
          isOnline: isOnline,
        ),
      )
      ..add(RetryInterceptor(dio, backoff: retryBackoff));
    if (config.isDev && log != null) {
      dio.interceptors.add(SafeLogInterceptor(log));
    }
    return dio;
  }
}

/// Retries a failed request, but only when that is safe:
///
/// - `GET` requests, on timeouts, connection errors and 5xx;
/// - a `POST` that carries an [idempotencyHeader] (a money record such as
///   a sales invoice), only on timeouts and connection errors: the server
///   answers a repeated key with the record it already made, so a retry
///   can never create a duplicate. The same key is sent again;
/// - never another POST, PATCH or DELETE, and never a 4xx;
/// - at most [maxRetries] times, waiting `backoff * 2^attempt` between.
final class RetryInterceptor extends Interceptor {
  new(
    this._dio, {
    this.maxRetries = 2,
    this.backoff = defaultBackoff,
    Future<void> Function(Duration delay)? wait,
  }) : _wait = wait ?? Future<void>.delayed;

  static const defaultBackoff = Duration(milliseconds: 400);
  static const _attemptKey = 'retry_attempt';

  final Dio _dio;
  final int maxRetries;
  final Duration backoff;
  final Future<void> Function(Duration delay) _wait;

  /// The header that makes a create POST safe to repeat
  /// (docs/api_contract.md).
  static const idempotencyHeader = 'Idempotency-Key';

  /// Whether [err] may be retried, ignoring the attempt count. Pure.
  static bool isRetriable(DioException err) {
    final transient = switch (err.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => true,
      _ => false,
    };
    final status = err.response?.statusCode ?? 0;
    return switch (err.requestOptions.method.toUpperCase()) {
      'GET' =>
        transient ||
            (err.type == DioExceptionType.badResponse &&
                status >= 500 &&
                status < 600),
      'POST' => transient && _hasIdempotencyKey(err.requestOptions),
      _ => false,
    };
  }

  static bool _hasIdempotencyKey(RequestOptions options) =>
      options.headers.entries.any(
        (h) =>
            h.key.toLowerCase() == idempotencyHeader.toLowerCase() &&
            h.value is String &&
            (h.value as String).isNotEmpty,
      );

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = (options.extra[_attemptKey] as int?) ?? 0;
    if (attempt >= maxRetries || !isRetriable(err)) {
      handler.next(err);
      return;
    }
    await _wait(backoff * (1 << attempt));
    options.extra[_attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<Object?>(options));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
