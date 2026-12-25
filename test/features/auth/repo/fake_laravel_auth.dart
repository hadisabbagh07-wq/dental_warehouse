import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dio/dio.dart';

String roleWire(Role role) => switch (role) {
  Role.superAdmin => 'super_admin',
  Role.admin => 'admin',
  Role.worker => 'worker',
};

/// The `user` object as the collection sends it.
Map<String, Object?> userJson(AppUserModel user) => {
  'id': user.id.value,
  'name': user.name,
  'email': user.email,
  'phone': null,
  'role': roleWire(user.role),
  'role_label': roleWire(user.role),
  'is_active': true,
};

Map<String, Object?> envelope(int code, Object? data, {String message = ''}) =>
    {'success': code < 400, 'code': code, 'message': message, 'data': data};

/// A tiny stand-in for the Laravel auth endpoints, following
/// docs/api_contract.md, so the API repository runs the shared contract.
final class FakeLaravelAuth implements HttpClientAdapter {
  new({List<FakeAccount>? accounts}) : accounts = accounts ?? DemoAccounts.all;

  final List<FakeAccount> accounts;
  final Map<String, AppUserModel> _tokens = {};
  bool offline = false;

  /// Emails of the accounts the dashboard stopped.
  final Set<String> disabled = {};
  int _next = 0;
  final List<RequestOptions> requests = [];

  /// Tokens revoked by `POST /auth/logout`.
  final List<String> revoked = [];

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
            ? _unauthenticated()
            : disabled.contains(user.email)
            ? _accountDisabled()
            : _json(200, userJson(user)),
      ('POST', '/auth/logout') => _logout(bearer),
      _ => _json(404, {'error_code': 'not_found'}, message: 'Not found'),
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
      return _json(401, {
        'error_code': 'invalid_credentials',
      }, message: FakeAuthRepo.wrongCredentialsMessage);
    }
    if (disabled.contains(account.user.email)) return _accountDisabled();
    final token = '${++_next}|sanctum';
    _tokens[token] = account.user;
    return _json(200, {
      'token': token,
      'token_type': 'Bearer',
      'user': userJson(account.user),
    });
  }

  ResponseBody _logout(String? bearer) {
    if (bearer == null || _tokens.remove(bearer) == null) {
      return _unauthenticated();
    }
    revoked.add(bearer);
    return _json(200, null);
  }

  static ResponseBody _accountDisabled() => _json(403, {
    'error_code': 'account_disabled',
  }, message: FakeAuthRepo.accountDisabledMessage);

  static ResponseBody _unauthenticated() => _json(401, {
    'error_code': 'unauthenticated',
  }, message: 'Unauthenticated.');

  static ResponseBody _json(int status, Object? data, {String message = ''}) =>
      ResponseBody.fromString(
        jsonEncode(envelope(status, data, message: message)),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
