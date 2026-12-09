import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/features/auth/data/models/permission_wire.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dio/dio.dart';

Map<String, Object?> userJson(AppUserModel user) => {
  'id': user.id.value,
  'name': user.name,
  'email': user.email,
  'role': roleToWire(user.role),
  'permissions': [
    for (final Permission p in user.permissions) permissionToWire(p),
  ],
};

/// A tiny stand-in for the Laravel auth endpoints, following
/// docs/api_contract.md, so the API repository runs the shared contract.
final class FakeLaravelAuth implements HttpClientAdapter {
  new({List<FakeAccount>? accounts}) : accounts = accounts ?? DemoAccounts.all;

  final List<FakeAccount> accounts;
  final Map<String, AppUserModel> _tokens = {};
  bool offline = false;
  int _next = 0;
  final List<RequestOptions> requests = [];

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
    final bearer = (options.headers['Authorization'] as String?)?.replaceFirst(
      'Bearer ',
      '',
    );
    final user = bearer == null ? null : _tokens[bearer];
    return switch ((options.method, options.path)) {
      ('POST', '/auth/login') => _login(options.data as Map<String, Object?>),
      ('GET', '/auth/me') =>
        user == null
            ? _json(401, {'message': 'Unauthenticated.'})
            : _json(200, {'data': userJson(user)}),
      ('POST', '/auth/logout') => _logout(bearer),
      _ => _json(404, {'message': 'Not found'}),
    };
  }

  ResponseBody _login(Map<String, Object?> body) {
    final account = accounts
        .where(
          (a) =>
              a.user.email == body['email'] && a.password == body['password'],
        )
        .firstOrNull;
    if (account == null) {
      return _json(422, {
        'message': FakeAuthRepo.wrongCredentialsMessage,
        'errors': {
          'email': [FakeAuthRepo.wrongCredentialsMessage],
        },
      });
    }
    final token = '${++_next}|sanctum';
    _tokens[token] = account.user;
    return _json(200, {'token': token, 'user': userJson(account.user)});
  }

  ResponseBody _logout(String? bearer) {
    if (bearer == null || _tokens.remove(bearer) == null) {
      return _json(401, {'message': 'Unauthenticated.'});
    }
    return ResponseBody.fromString('', 204);
  }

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
