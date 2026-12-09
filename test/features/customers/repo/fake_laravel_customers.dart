import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/features/customers/data/models/customer_response_model.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dio/dio.dart';

/// A small stand-in for the Laravel customer endpoints
/// (docs/api_contract.md), checking permissions like the server.
final class FakeLaravelCustomers implements HttpClientAdapter {
  new({required this.permissions, this.pageSize = 20})
    : _rows = [
        for (final c in fakeCustomers)
          CustomerResponseModel.fromCustomer(c).toJson(),
      ];

  Set<Permission> permissions;
  final int pageSize;
  final List<Map<String, Object?>> _rows;
  bool offline = false;
  final List<RequestOptions> requests = [];

  int get _nextId =>
      _rows.map((r) => r['id']! as int).fold(0, (a, b) => a > b ? a : b) + 1;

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
    final segments = Uri.parse(options.path).pathSegments;
    final id = segments.length > 1 ? int.tryParse(segments[1]) : null;
    final index = id == null ? -1 : _rows.indexWhere((r) => r['id'] == id);
    final can = permissions.contains;

    switch ((options.method, segments.length)) {
      case ('GET', 1):
        return _list(options.queryParameters);
      case ('POST', 1):
        if (!can(Permission.manageCustomers)) return _status(403);
        final row = {
          ...(options.data as Map<String, Object?>),
          'id': _nextId,
          'credit_limit': {'usd_cents': null, 'syp': null},
        };
        _rows.insert(0, row);
        return _one(row);
      case (_, 2) when index < 0:
        return _status(404);
      case ('GET', 2):
        return _one(_rows[index]);
      case ('PATCH', 2):
        if (!can(Permission.manageCustomers)) return _status(403);
        _rows[index] = {
          ..._rows[index],
          ...(options.data as Map<String, Object?>),
        };
        return _one(_rows[index]);
      case ('DELETE', 2):
        if (!can(Permission.deleteCustomer)) return _status(403);
        _rows.removeAt(index);
        return ResponseBody.fromString('', 204);
      case ('PATCH', 3) when segments[2] == 'credit-limit':
        if (index < 0) return _status(404);
        if (!can(Permission.editCreditLimit)) return _status(403);
        _rows[index] = {..._rows[index], 'credit_limit': options.data};
        return _one(_rows[index]);
      default:
        return _status(404);
    }
  }

  Map<String, Object?> _visible(Map<String, Object?> row) =>
      permissions.contains(Permission.viewDebts)
      ? row
      : ({...row}..remove('credit_limit'));

  ResponseBody _list(Map<String, dynamic> query) {
    final q = (query['q'] as String? ?? '').toLowerCase();
    final page = query['page'] as int? ?? 1;
    final matches = _rows.where((r) {
      if (q.isEmpty) return true;
      return [
        r['name'],
        r['phone'],
        r['phone2'],
        r['organization'],
      ].whereType<String>().any((v) => v.toLowerCase().contains(q));
    }).toList();
    final last = matches.isEmpty ? 1 : (matches.length / pageSize).ceil();
    return _json(200, {
      'data': matches
          .skip((page - 1) * pageSize)
          .take(pageSize)
          .map(_visible)
          .toList(),
      'meta': {'current_page': page, 'last_page': last},
    });
  }

  ResponseBody _one(Map<String, Object?> row) =>
      _json(200, {'data': _visible(row)});

  static ResponseBody _status(int status) =>
      _json(status, {'message': 'HTTP $status'});

  static ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
