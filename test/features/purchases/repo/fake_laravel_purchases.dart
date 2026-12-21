import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dio/dio.dart';

/// A stand-in for the Laravel purchase endpoints: the envelope, the query
/// string, and the cost amounts Laravel sends to admins (`total`,
/// `unit_cost`, `line_total`), which the app must never read.
final class FakeLaravelPurchases implements HttpClientAdapter {
  /// Who calls: an admin, or a worker (`403`).
  bool admin = true;
  bool offline = false;
  final List<RequestOptions> requests = [];

  late final FakePurchasesRepo _server = FakePurchasesRepo(
    latency: Duration.zero,
    isAdmin: () => admin,
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    final q = options.uri.queryParameters;
    return switch (options.uri.pathSegments) {
      ['purchases'] => _send(
        await _server.purchases(
          PurchasesQueryRequest(
            search: q['search'] ?? '',
            page: int.tryParse(q['page'] ?? '') ?? 1,
            perPage: int.tryParse(q['per_page'] ?? '') ?? 15,
          ),
        ),
      ),
      ['purchases', final id] => _send(
        await _server.purchase(int.tryParse(id) ?? 0),
      ),
      _ => _json(404, {'error_code': 'not_found'}, 'Not found'),
    };
  }

  static ResponseBody _send(ApiResult<Object?> result) => switch (result) {
    Success(data: final PageData<PurchaseModel> page) => _json(
      200,
      _withCosts({
        'items': jsonDecode(jsonEncode(page.items)),
        'pagination': {
          'current_page': page.pagination.currentPage,
          'last_page': page.pagination.lastPage,
          'per_page': page.pagination.perPage,
          'total': page.pagination.total,
        },
      }),
      '',
    ),
    Success(:final data) => _json(
      200,
      _withCosts(jsonDecode(jsonEncode(data))),
      '',
    ),
    Failure(:final error) => _json(error.statusCode ?? 500, {
      'error_code': error.code,
    }, error.message ?? ''),
  };

  /// Adds the cost amounts Laravel sends to admins.
  static Object? _withCosts(Object? json) {
    const money = {'usd': 160, 'syp': 2080000};
    Map<String, Object?> purchase(Map<String, Object?> p) => {
      ...p,
      'total': money,
      if (p['items'] case final List<Object?> items)
        'items': [
          for (final i in items)
            {
              ...i! as Map<String, Object?>,
              'unit_cost': money,
              'line_total': money,
            },
        ],
    };
    return switch (json) {
      {'items': final List<Object?> rows, 'pagination': final page} => {
        'items': [for (final r in rows) purchase(r! as Map<String, Object?>)],
        'pagination': page,
      },
      final Map<String, Object?> p => purchase(p),
      _ => json,
    };
  }

  static ResponseBody _json(int status, Object? data, String message) =>
      ResponseBody.fromString(
        jsonEncode({
          'success': status < 400,
          'code': status,
          'message': message,
          'data': data,
        }),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
