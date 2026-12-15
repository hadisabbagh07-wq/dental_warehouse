import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';

/// Whether the device has a network connection right now.
typedef ConnectivityCheck = Future<bool> Function();

/// The app's one request interceptor (CLAUDE.md v2 section 3):
///
/// - `Authorization: Bearer <token>` when a token is stored;
/// - `Accept-Language` from `locale` (Arabic by default);
/// - fails fast with a connection error when `isOnline` says the device is
///   offline, instead of waiting for a timeout;
/// - calls `onUnauthorized` when the server answers 401 to an authenticated
///   call outside the sign-in flow ([EndPoints.sessionPaths]): a wrong
///   password is a 422, and a 401 on logout or `me` is handled by the auth
///   repo itself.
final class AppInterceptor extends QueuedInterceptor {
  new(
    this._tokens, {
    this._onUnauthorized,
    this._isOnline,
    this._locale = _arabic,
  });

  final TokenService _tokens;
  final void Function()? _onUnauthorized;
  final ConnectivityCheck? _isOnline;
  final String Function() _locale;

  static String _arabic() => 'ar';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final isOnline = _isOnline;
    if (isOnline != null && !await isOnline()) {
      handler.reject(
        DioException.connectionError(
          requestOptions: options,
          reason: 'offline',
        ),
      );
      return;
    }
    options.headers['Accept-Language'] = _locale();
    final token = await _tokens.read();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final hadToken = err.requestOptions.headers.containsKey('Authorization');
    if (err.response?.statusCode == 401 &&
        hadToken &&
        !_isWrongCredentials(err.response?.data) &&
        !EndPoints.sessionPaths.contains(err.requestOptions.path)) {
      _onUnauthorized?.call();
    }
    handler.next(err);
  }

  /// `401 invalid_credentials` is a wrong email or password on login, not
  /// an expired session (docs/api_contract.md).
  static bool _isWrongCredentials(Object? body) =>
      body is Map &&
      body['data'] is Map &&
      (body['data'] as Map)['error_code'] == 'invalid_credentials';
}
