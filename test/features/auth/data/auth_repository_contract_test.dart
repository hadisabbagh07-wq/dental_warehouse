import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/data/api_auth_repository.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_auth.dart';

/// What each implementation gives the shared contract.
typedef Harness = ({
  AuthRepository repo,
  TokenService tokens,
  void Function({required bool offline}) setOffline,
});

Credentials creds(String email, String password) =>
    Credentials.validate(email: email, password: password).valueOrNull!;

void main() {
  runContract('FakeAuthRepository', () {
    final tokens = InMemoryTokenService();
    final repo = FakeAuthRepository(tokens: tokens, latency: Duration.zero);
    return (
      repo: repo,
      tokens: tokens,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runContract('ApiAuthRepository', () {
    final tokens = InMemoryTokenService();
    final server = FakeLaravelAuth();
    final dio = RequestConfiguration.createDio(
      config: AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: 'https://api.example.com',
        useFakeData: false,
      ),
      tokens: tokens,
      adapter: server,
    );
    return (
      repo: ApiAuthRepository(dio: dio, tokens: tokens),
      tokens: tokens,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });
}

void runContract(String name, Harness Function() create) {
  group('$name contract', () {
    late Harness h;
    setUp(() => h = create());

    test('there is no session before signing in', () async {
      expect((await h.repo.currentUser()).valueOrNull, isNull);
    });

    test('the demo worker signs in with worker permissions', () async {
      final result = await h.repo.signIn(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      final user = result.valueOrNull!;
      expect(user.role, Role.worker);
      expect(user.email, DemoAccounts.workerEmail);
      expect(user.permissions, {
        Permission.createSalesInvoice,
        Permission.manageCustomers,
      });
      expect(await h.tokens.read(), isNotNull);
      expect((await h.repo.currentUser()).valueOrNull, user);
    });

    test('the demo admin has every permission', () async {
      final user = (await h.repo.signIn(
        creds(DemoAccounts.adminEmail, DemoAccounts.adminPassword),
      )).valueOrNull!;
      expect(user.role, Role.admin);
      expect(user.permissions, Permission.values.toSet());
    });

    test('a wrong password is a validation failure on email', () async {
      final result = await h.repo.signIn(
        creds(DemoAccounts.workerEmail, 'WrongPass1'),
      );
      final failure = result.failureOrNull! as ValidationFailure;
      expect(failure.errorsFor(Credentials.emailField), [
        FakeAuthRepository.wrongCredentialsMessage,
      ]);
      expect(await h.tokens.read(), isNull);
    });

    test('signing out ends the session', () async {
      await h.repo.signIn(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      expect((await h.repo.signOut()).isSuccess, isTrue);
      expect(await h.tokens.read(), isNull);
      expect((await h.repo.currentUser()).valueOrNull, isNull);
    });

    test('an expired or unknown token is cleared, not an error', () async {
      await h.tokens.write('stale-token');
      final result = await h.repo.currentUser();
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, isNull);
      expect(await h.tokens.read(), isNull);
    });

    test('offline: sign-in and restore fail, the token is kept', () async {
      await h.repo.signIn(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      h.setOffline(offline: true);
      expect(
        (await h.repo.currentUser()).failureOrNull,
        const NetworkFailure(),
      );
      expect(await h.tokens.read(), isNotNull);
      expect(
        (await h.repo.signIn(
          creds(DemoAccounts.adminEmail, DemoAccounts.adminPassword),
        )).failureOrNull,
        const NetworkFailure(),
      );
    });

    test('offline: signing out still ends the local session', () async {
      await h.repo.signIn(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      h.setOffline(offline: true);
      expect((await h.repo.signOut()).isSuccess, isTrue);
      expect(await h.tokens.read(), isNull);
    });
  });
}
