import 'package:dental_warehouse/core/network/token_store.dart';
import 'package:dio/dio.dart';

/// Adds `Authorization: Bearer <token>` when a token is stored.
final class AuthInterceptor extends QueuedInterceptor {
  new(this._tokens);

  final TokenStore _tokens;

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
}
