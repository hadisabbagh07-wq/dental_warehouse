import 'package:dental_warehouse/core/network/token_store.dart';
import 'package:dio/dio.dart';

/// Adds `Authorization: Bearer <token>` when a token is stored, and calls
/// `onUnauthorized` when the server answers 401 to an authenticated call.
///
/// Login and logout are skipped: a wrong password is a 422, and a 401 on
/// logout only means the token was already gone.
final class AuthInterceptor extends QueuedInterceptor {
  new(this._tokens, {this._onUnauthorized});

  final TokenStore _tokens;
  final void Function()? _onUnauthorized;

  static const _sessionPaths = {'/auth/login', '/auth/logout', '/auth/me'};

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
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
        !_sessionPaths.contains(err.requestOptions.path)) {
      _onUnauthorized?.call();
    }
    handler.next(err);
  }
}
