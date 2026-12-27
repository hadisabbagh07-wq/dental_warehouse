import 'dart:async';

import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/logic/interceptors/safe_log_interceptor.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';

/// Builds the app's single [Dio] instance (CLAUDE.md v2 section 5).
abstract final class RequestConfiguration {
  static const connectTimeout = Duration(seconds: 15);
  static const sendTimeout = Duration(seconds: 30);
  static const receiveTimeout = Duration(seconds: 30);

  /// Up to 6 photos on a slow phone network. A `POST` is never retried, so
  /// giving up early could leave a saved product that looks unsaved.
  static const uploadTimeout = Duration(minutes: 3);

  /// Options of a request that uploads photos.
  static Options upload() =>
      Options(sendTimeout: uploadTimeout, receiveTimeout: uploadTimeout);

  /// Interceptor order: [AppInterceptor] (auth, locale, offline, session
  /// end), then [RetryInterceptor] (GET only), then safe logging (dev only).
  /// Repos map failures with `ErrorHandler.guard`.
  static Dio createDio({
    required AppConfig config,
    required TokenService tokens,
    void Function(String line)? log,
    HttpClientAdapter? adapter,
    void Function(SessionEnd why)? onSessionEnded,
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
          onSessionEnded: onSessionEnded,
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
/// - never a POST, PUT, PATCH or DELETE, even with an [idempotencyHeader]:
///   the backend does not honour the key yet, so a retry could create a
///   duplicate invoice, payment or return (ADR-0005);
/// - never a 4xx;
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

  /// The header that will make a money POST safe to repeat once the backend
  /// honours it (docs/api_contract.md, "Backend follow-ups"). Sending it is
  /// harmless; it does not enable a retry.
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
      _ => false,
    };
  }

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
