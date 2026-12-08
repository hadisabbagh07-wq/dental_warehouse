import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ValidationFailure failureOf(String email, String password) =>
      Credentials.validate(email: email, password: password).failureOrNull!
          as ValidationFailure;

  test('accepts a valid email and a password of 8 characters', () {
    final result = Credentials.validate(
      email: '  Worker@Demo.Local ',
      password: 'Worker1!',
    );
    final credentials = result.valueOrNull!;
    expect(credentials.email, 'worker@demo.local');
    expect(credentials.password, 'Worker1!');
  });

  test('the password is kept as typed, spaces included', () {
    final credentials = Credentials.validate(
      email: 'a@b.co',
      password: ' pass word ',
    ).valueOrNull!;
    expect(credentials.password, ' pass word ');
  });

  test('empty fields are required', () {
    final failure = failureOf('  ', '');
    expect(failure.errorsFor(Credentials.emailField), [
      CredentialsError.emailRequired,
    ]);
    expect(failure.errorsFor(Credentials.passwordField), [
      CredentialsError.passwordRequired,
    ]);
  });

  test('rejects badly formed emails', () {
    for (final email in [
      'worker',
      'worker@',
      '@demo.local',
      'worker@demo',
      'wor ker@demo.local',
      'a@b@c.com',
    ]) {
      expect(failureOf(email, 'Password1').errorsFor(Credentials.emailField), [
        CredentialsError.emailInvalid,
      ], reason: email);
    }
  });

  test('a password shorter than 8 characters is too short', () {
    final failure = failureOf('a@b.co', '1234567');
    expect(failure.errorsFor(Credentials.passwordField), [
      CredentialsError.passwordTooShort,
    ]);
    expect(failure.errorsFor(Credentials.emailField), isEmpty);
  });

  test('toString never shows the password', () {
    final credentials = Credentials.validate(
      email: 'a@b.co',
      password: 'Secret123!',
    ).valueOrNull!;
    expect(credentials.toString(), isNot(contains('Secret123!')));
  });
}
