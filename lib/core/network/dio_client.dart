import 'package:dental_warehouse/app/env.dart';
import 'package:dental_warehouse/core/network/interceptors/auth_interceptor.dart';
import 'package:dental_warehouse/core/network/interceptors/error_interceptor.dart';
import 'package:dental_warehouse/core/network/interceptors/safe_log_interceptor.dart';
import 'package:dental_warehouse/core/network/token_store.dart';
import 'package:dio/dio.dart';

/// Builds the app's single [Dio] instance.
///
/// Interceptor order: auth, then safe logging (dev only), then error mapping
/// last so every failure reaches repositories as an `ApiException`.
Dio createDioClient({
  required AppConfig config,
  required TokenStore tokenStore,
  void Function(String line)? log,
  HttpClientAdapter? adapter,
  void Function()? onUnauthorized,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: const {'Accept': 'application/json', 'Accept-Language': 'ar'},
    ),
  );
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.add(
    AuthInterceptor(tokenStore, onUnauthorized: onUnauthorized),
  );
  if (config.isDev && log != null) {
    dio.interceptors.add(SafeLogInterceptor(log));
  }
  dio.interceptors.add(ErrorInterceptor());
  return dio;
}
