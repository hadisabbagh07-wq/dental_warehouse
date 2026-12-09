import 'package:dio/dio.dart';

/// Logs method, path and status only.
///
/// Never logs headers (token), query strings (may hold search text or
/// credentials) or bodies (passwords, customer data). CLAUDE.md section 8.
final class SafeLogInterceptor extends Interceptor {
  new(this._log);

  final void Function(String line) _log;
  static const _startKey = 'safe_log_start';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now();
    _log('-> ${options.method} ${options.uri.path}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final options = response.requestOptions;
    _log(
      '<- ${response.statusCode} ${options.method} ${options.uri.path}'
      '${_elapsed(options)}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    final status = err.response?.statusCode?.toString() ?? err.type.name;
    _log(
      'x  $status ${options.method} ${options.uri.path}${_elapsed(options)}',
    );
    handler.next(err);
  }

  String _elapsed(RequestOptions options) {
    final start = options.extra[_startKey];
    if (start is! DateTime) return '';
    return ' (${DateTime.now().difference(start).inMilliseconds} ms)';
  }
}
