import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Answers every request with a fixed status and JSON body, and records the
/// last request so tests can inspect headers. With [statuses], the n-th
/// call answers the n-th status (the last one repeats); [calls] counts.
final class FakeAdapter implements HttpClientAdapter {
  new({
    this.status = 200,
    this.body = const {'ok': true},
    this.error,
    this.statuses,
  });

  final int status;
  final Object? body;
  final DioExceptionType? error;
  final List<int>? statuses;
  RequestOptions? lastRequest;
  final List<RequestOptions> requests = [];
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    requests.add(options);
    calls++;
    if (error != null) {
      throw DioException(requestOptions: options, type: error!);
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      switch (statuses) {
        final List<int> list when list.isNotEmpty =>
          list[(calls - 1).clamp(0, list.length - 1)],
        _ => status,
      },
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
