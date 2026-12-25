import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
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
/// - calls `onSessionEnded` when the server answers 401 or
///   `403 account_disabled` to an authenticated call outside the sign-in
///   flow ([EndPoints.sessionPaths]): login, logout and `me` are handled by
///   the auth repo itself.
final class AppInterceptor extends QueuedInterceptor {
  new(
    this._tokens, {
    this._onSessionEnded,
    this._isOnline,
    this._locale = _arabic,
  });

  final TokenService _tokens;
  final void Function(SessionEnd why)? _onSessionEnded;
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
    if (hadToken && !EndPoints.sessionPaths.contains(err.requestOptions.path)) {
      if (_sessionEnd(err.response) case final why?) _onSessionEnded?.call(why);
    }
    handler.next(err);
  }

  /// Null when the answer does not end the session. `401
  /// invalid_credentials` is a wrong email or password on login, and every
  /// other 403 is about one action (docs/api_contract.md).
  static SessionEnd? _sessionEnd(Response<Object?>? response) {
    final code = switch (response?.data) {
      {'data': {'error_code': final Object? code}} => code,
      _ => null,
    };
    return switch (response?.statusCode) {
      401 when code != ApiCodes.invalidCredentials => SessionEnd.expired,
      403 when code == ApiCodes.accountDisabled => SessionEnd.accountDisabled,
      _ => null,
    };
  }
}
