import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dio/dio.dart';

/// A small stand-in for the Laravel customer endpoints
/// (docs/api_contract.md): the envelope, `search` / `role` / `page`, and
/// the `403` Laravel answers today to a worker's `PUT`.
final class FakeLaravelCustomers implements HttpClientAdapter {
  new({required this.permissions, this.pageSize = 20})
    : _rows = [for (final c in fakeCustomers) c.toJson()];

  Set<Permission> permissions;
  final int pageSize;
  final List<Map<String, Object?>> _rows;
  bool offline = false;
  final List<RequestOptions> requests = [];

  static const _labels = {
    'student': 'طالب',
    'doctor': 'طبيب',
    'pharmacist': 'صيدلي',
    'public': 'عموم',
  };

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
        if (!can(Permission.manageCustomers)) return _forbidden();
        final row = _saved(options.data, _nextId);
        _rows.insert(0, row);
        return _json(201, row, message: 'تمت الإضافة بنجاح.');
      case (_, 2) when index < 0:
        return _json(404, {'error_code': 'not_found'}, message: 'غير موجود');
      case ('GET', 2):
        return _json(200, _rows[index]);
      case ('PUT', 2):
        // Laravel today: admins only (ADR-0005, backend follow-up).
        if (!can(Permission.deleteCustomer)) return _forbidden();
        _rows[index] = _saved(
          options.data,
          id!,
          createdAt: _rows[index]['created_at'],
        );
        return _json(200, _rows[index]);
      case ('DELETE', 2):
        if (!can(Permission.deleteCustomer)) return _forbidden();
        _rows.removeAt(index);
        return _json(200, null, message: 'تم الحذف.');
      default:
        return _json(404, {'error_code': 'not_found'}, message: 'غير موجود');
    }
  }

  static Map<String, Object?> _saved(
    Object? body,
    int id, {
    Object? createdAt = '2026-12-11T19:59:31+00:00',
  }) {
    final b = body! as Map<String, Object?>;
    return {
      'id': id,
      'name': b['name'],
      'shop_name': b['shop_name'],
      'role': b['role'],
      'role_label': _labels[b['role']],
      'phone': b['phone'],
      'address': b['address'],
      'notes': b['notes'],
      'created_at': createdAt,
    };
  }

  ResponseBody _list(Map<String, dynamic> query) {
    final q = (query['search'] as String? ?? '').toLowerCase();
    final role = query['role'] as String?;
    final page = query['page'] as int? ?? 1;
    final matches = _rows.where((r) {
      if (role != null && r['role'] != role) return false;
      if (q.isEmpty) return true;
      return [
        r['name'],
        r['phone'],
        r['shop_name'],
      ].whereType<String>().any((v) => v.toLowerCase().contains(q));
    }).toList();
    final last = matches.isEmpty ? 1 : (matches.length / pageSize).ceil();
    return _json(200, {
      'items': matches.skip((page - 1) * pageSize).take(pageSize).toList(),
      'pagination': {
        'current_page': page,
        'last_page': last,
        'per_page': pageSize,
        'total': matches.length,
      },
    });
  }

  static ResponseBody _forbidden() =>
      _json(403, {'error_code': 'forbidden'}, message: 'غير مسموح');

  static ResponseBody _json(int status, Object? data, {String message = ''}) =>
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
