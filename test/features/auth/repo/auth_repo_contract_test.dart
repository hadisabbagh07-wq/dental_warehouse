import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo_impl.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/auth/web_services/auth_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_auth.dart';

/// What each implementation gives the shared contract.
typedef Harness = ({
  AuthRepo repo,
  TokenService tokens,
  void Function({required bool offline}) setOffline,
  void Function(String email) disable,
});

Credentials creds(String email, String password) =>
    Credentials.validate(email: email, password: password).valueOrNull!;

void main() {
  runContract('FakeAuthRepo', () {
    final tokens = InMemoryTokenService();
    final repo = FakeAuthRepo(tokens: tokens, latency: Duration.zero);
    return (
      repo: repo,
      tokens: tokens,
      setOffline: ({required offline}) => repo.offline = offline,
      disable: repo.disabled.add,
    );
  });

  runContract('AuthRepoImpl', () {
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
      repo: AuthRepoImpl(AuthWebServices(dio), tokens),
      tokens: tokens,
      setOffline: ({required offline}) => server.offline = offline,
      disable: server.disabled.add,
    );
  });
}

void runContract(String name, Harness Function() create) {
  group('$name contract', () {
    late Harness h;
    setUp(() => h = create());

    test('there is no session before signing in', () async {
      expect((await h.repo.currentUser()).dataOrNull, isNull);
    });

    test('the demo worker signs in with worker permissions', () async {
      final result = await h.repo.login(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      final user = result.dataOrNull!;
      expect(user.role, Role.worker);
      expect(user.email, DemoAccounts.workerEmail);
      expect(user.permissions, {
        Permission.createSalesInvoice,
        Permission.cancelDraft,
        Permission.manageCustomers,
        Permission.connectPrinter,
      });
      expect(await h.tokens.read(), isNotNull);
      expect((await h.repo.currentUser()).dataOrNull, user);
    });

    test('the demo admin has every permission', () async {
      final user = (await h.repo.login(
        creds(DemoAccounts.adminEmail, DemoAccounts.adminPassword),
      )).dataOrNull!;
      expect(user.role, Role.admin);
      expect(user.permissions, Permission.values.toSet());
    });

    test('a wrong password is invalid_credentials, not an expiry', () async {
      final result = await h.repo.login(
        creds(DemoAccounts.workerEmail, 'WrongPass1'),
      );
      final failure = result.errorOrNull!;
      expect(failure.type, ApiErrorType.unauthorized);
      expect(failure.code, ApiCodes.invalidCredentials);
      expect(failure.message, FakeAuthRepo.wrongCredentialsMessage);
      expect(await h.tokens.read(), isNull);
    });

    test('a super admin is refused and nothing is stored', () async {
      final result = await h.repo.login(
        creds(DemoAccounts.superAdminEmail, DemoAccounts.superAdminPassword),
      );
      expect(result.errorOrNull, AuthRepo.dashboardOnlyError);
      expect(await h.tokens.read(), isNull);
      expect((await h.repo.currentUser()).dataOrNull, isNull);
    });

    test('a stopped account cannot sign in: account_disabled', () async {
      h.disable(DemoAccounts.workerEmail);
      final error = (await h.repo.login(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      )).errorOrNull!;
      expect(error.type, ApiErrorType.permission);
      expect(error.code, ApiCodes.accountDisabled);
      expect(await h.tokens.read(), isNull);
    });

    test('an account stopped later: restore fails, token cleared', () async {
      await h.repo.login(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      h.disable(DemoAccounts.workerEmail);
      final error = (await h.repo.currentUser()).errorOrNull!;
      expect(error.code, ApiCodes.accountDisabled);
      expect(await h.tokens.read(), isNull);
      expect((await h.repo.currentUser()).isSuccess, isTrue);
    });

    test('signing out ends the session', () async {
      await h.repo.login(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      expect((await h.repo.logout()).isSuccess, isTrue);
      expect(await h.tokens.read(), isNull);
      expect((await h.repo.currentUser()).dataOrNull, isNull);
    });

    test('an expired or unknown token is cleared, not an error', () async {
      await h.tokens.write('stale-token');
      final result = await h.repo.currentUser();
      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, isNull);
      expect(await h.tokens.read(), isNull);
    });

    test('offline: sign-in and restore fail, the token is kept', () async {
      await h.repo.login(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      h.setOffline(offline: true);
      expect(
        (await h.repo.currentUser()).errorOrNull,
        const ApiError(ApiErrorType.network),
      );
      expect(await h.tokens.read(), isNotNull);
      expect(
        (await h.repo.login(
          creds(DemoAccounts.adminEmail, DemoAccounts.adminPassword),
        )).errorOrNull,
        const ApiError(ApiErrorType.network),
      );
    });

    test('offline: signing out still ends the local session', () async {
      await h.repo.login(
        creds(DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      );
      h.setOffline(offline: true);
      expect((await h.repo.logout()).isSuccess, isTrue);
      expect(await h.tokens.read(), isNull);
    });
  });
}
