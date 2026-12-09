import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:dental_warehouse/features/auth/presentation/login/login_controller.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_app.dart';
import 'auth_test_scope.dart';

void main() {
  late AuthHarness h;
  late ProviderContainer c;

  setUp(() async {
    h = AuthHarness();
    c = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(fakeConfig()),
        ...h.overrides,
      ],
    );
    addTearDown(c.dispose);
    c
      ..listen(loginControllerProvider, (_, _) {})
      ..listen(sessionControllerProvider, (_, _) {});
    await c.read(sessionControllerProvider.future);
  });

  LoginController notifier() => c.read(loginControllerProvider.notifier);

  test('local validation errors are codes per field', () async {
    await notifier().submit(email: 'nope', password: '123');
    final state = c.read(loginControllerProvider);
    expect(state.submitting, isFalse);
    expect(state.fieldErrors[Credentials.emailField], [
      CredentialsError.emailInvalid,
    ]);
    expect(state.fieldErrors[Credentials.passwordField], [
      CredentialsError.passwordTooShort,
    ]);
  });

  test('editing a field clears its error only', () async {
    await notifier().submit(email: '', password: '');
    notifier().edited(Credentials.emailField);
    final state = c.read(loginControllerProvider);
    expect(state.fieldErrors.containsKey(Credentials.emailField), isFalse);
    expect(state.fieldErrors.containsKey(Credentials.passwordField), isTrue);
  });

  test('wrong credentials show the server message on email', () async {
    await notifier().submit(
      email: DemoAccounts.workerEmail,
      password: 'WrongPass!',
    );
    expect(c.read(loginControllerProvider).fieldErrors['email'], [
      FakeAuthRepository.wrongCredentialsMessage,
    ]);
    expect(c.read(sessionControllerProvider).value, isNull);
  });

  test('offline is a form-level failure', () async {
    h.repo.offline = true;
    await notifier().submit(
      email: DemoAccounts.workerEmail,
      password: DemoAccounts.workerPassword,
    );
    expect(c.read(loginControllerProvider).failure, const NetworkFailure());
    notifier().edited(Credentials.passwordField);
    expect(c.read(loginControllerProvider).failure, isNull);
  });

  test('success signs the user in and resets the form', () async {
    final pending = notifier().submit(
      email: DemoAccounts.adminEmail,
      password: DemoAccounts.adminPassword,
    );
    expect(c.read(loginControllerProvider).submitting, isTrue);
    // A second tap while submitting is ignored.
    await notifier().submit(email: 'x', password: 'y');
    await pending;
    expect(c.read(loginControllerProvider), const LoginState());
    expect(
      c.read(sessionControllerProvider).value?.email,
      DemoAccounts.adminEmail,
    );
  });
}
