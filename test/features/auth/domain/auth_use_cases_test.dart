import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:dental_warehouse/features/auth/domain/use_cases/restore_session.dart';
import 'package:dental_warehouse/features/auth/domain/use_cases/sign_in.dart';
import 'package:dental_warehouse/features/auth/domain/use_cases/sign_out.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthenticator extends Mock implements Authenticator;

class _MockSessionReader extends Mock implements SessionReader;

const _user = AppUser(
  id: UserId(1),
  name: 'سامر',
  email: 'worker@demo.local',
  role: Role.worker,
  permissions: {Permission.createSalesInvoice},
);

void main() {
  setUpAll(() {
    registerFallbackValue(
      Credentials.validate(email: 'a@b.co', password: '12345678').valueOrNull,
    );
  });

  group('SignIn', () {
    late _MockAuthenticator authenticator;
    late SignIn signIn;

    setUp(() {
      authenticator = _MockAuthenticator();
      signIn = SignIn(authenticator);
    });

    test('invalid input never reaches the server', () async {
      final result = await signIn(email: 'nope', password: '1');
      expect(result.failureOrNull, isA<ValidationFailure>());
      verifyNever(() => authenticator.signIn(any()));
    });

    test('valid input signs in with the cleaned email', () async {
      when(() => authenticator.signIn(any()))
          .thenAnswer((_) async => const Success(_user));

      final result = await signIn(
        email: ' Worker@demo.local',
        password: 'Worker123!',
      );

      expect(result, const Success(_user));
      final sent =
          verify(() => authenticator.signIn(captureAny())).captured.single
              as Credentials;
      expect(sent.email, 'worker@demo.local');
    });

    test('server failures pass through unchanged', () async {
      when(() => authenticator.signIn(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      expect(
        await signIn(email: 'a@b.co', password: '12345678'),
        const Err<AppUser>(NetworkFailure()),
      );
    });
  });

  test('SignOut delegates to the authenticator', () async {
    final authenticator = _MockAuthenticator();
    when(authenticator.signOut).thenAnswer((_) async => const Success(null));
    expect(await SignOut(authenticator)(), const Success<void>(null));
    verify(authenticator.signOut).called(1);
  });

  group('RestoreSession', () {
    test('returns the current user, or null when signed out', () async {
      final reader = _MockSessionReader();
      when(reader.currentUser).thenAnswer((_) async => const Success(_user));
      expect(await RestoreSession(reader)(), const Success<AppUser?>(_user));

      when(reader.currentUser).thenAnswer((_) async => const Success(null));
      expect(await RestoreSession(reader)(), const Success<AppUser?>(null));
    });

    test('a network failure is reported so the splash can retry', () async {
      final reader = _MockSessionReader();
      when(reader.currentUser)
          .thenAnswer((_) async => const Err(NetworkFailure()));
      expect(
        await RestoreSession(reader)(),
        const Err<AppUser?>(NetworkFailure()),
      );
    });
  });
}
