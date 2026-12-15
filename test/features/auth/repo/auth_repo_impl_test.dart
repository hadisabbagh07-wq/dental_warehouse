import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/data/requests/login_request.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo_impl.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/auth/web_services/auth_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';
import 'fake_laravel_auth.dart';

final _config = AppConfig.resolve(
  flavor: Flavor.dev,
  apiBaseUrl: 'https://api.example.com',
  useFakeData: false,
);

final Credentials _creds = Credentials.validate(
  email: DemoAccounts.workerEmail,
  password: DemoAccounts.workerPassword,
).valueOrNull!;

void main() {
  test('login sends email, password and device name', () async {
    final server = FakeLaravelAuth();
    final tokens = InMemoryTokenService();
    final repo = AuthRepoImpl(
      AuthWebServices(
        RequestConfiguration.createDio(
          config: _config,
          tokens: tokens,
          adapter: server,
        ),
      ),
      tokens,
    );
    await repo.login(_creds);
    final request = server.requests.single;
    expect(request.data, {
      'email': DemoAccounts.workerEmail,
      'password': DemoAccounts.workerPassword,
      'device_name': LoginRequest.defaultDeviceName,
    });
    expect(request.headers.containsKey('Authorization'), isFalse);

    await repo.currentUser();
    expect(
      server.requests.last.headers['Authorization'],
      startsWith('Bearer '),
    );
  });

  test('a bad login payload stores no token', () async {
    final tokens = InMemoryTokenService();
    for (final body in [
      {
        'token': 't',
        'user': {'id': 1, 'name': 'x', 'email': 'e', 'role': 'owner'},
      },
      {
        'token': '',
        'user': {'id': 1, 'name': 'x', 'email': 'e', 'role': 'worker'},
      },
      {'user': null},
    ]) {
      final repo = AuthRepoImpl(
        AuthWebServices(
          RequestConfiguration.createDio(
            config: _config,
            tokens: tokens,
            adapter: FakeAdapter(body: body),
          ),
        ),
        tokens,
      );
      expect(
        (await repo.login(_creds)).errorOrNull,
        isA<ApiError>().having((e) => e.type, 'type', ApiErrorType.unknown),
        reason: '$body',
      );
      expect(await tokens.read(), isNull);
    }
  });

  test('signing out without a token does not call the server', () async {
    final server = FakeLaravelAuth();
    final tokens = InMemoryTokenService();
    final repo = AuthRepoImpl(
      AuthWebServices(
        RequestConfiguration.createDio(
          config: _config,
          tokens: tokens,
          adapter: server,
        ),
      ),
      tokens,
    );
    expect((await repo.logout()).isSuccess, isTrue);
    expect(server.requests, isEmpty);
  });

  test('a server error on /auth/me keeps the session for a retry', () async {
    final tokens = InMemoryTokenService('1|t');
    final repo = AuthRepoImpl(
      AuthWebServices(
        RequestConfiguration.createDio(
          config: _config,
          tokens: tokens,
          adapter: FakeAdapter(status: 503, body: const {'message': 'down'}),
        ),
      ),
      tokens,
    );
    expect(
      (await repo.currentUser()).errorOrNull,
      const ApiError(ApiErrorType.server, statusCode: 503, message: 'down'),
    );
    expect(await tokens.read(), '1|t');
  });
}
