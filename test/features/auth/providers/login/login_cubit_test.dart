import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_cubit.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_state.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepo extends Mock implements AuthRepo;

void main() {
  late FakeAuthRepo repo;
  late SessionCubit session;

  setUp(() {
    repo = FakeAuthRepo(tokens: InMemoryTokenService(), latency: Duration.zero);
    session = SessionCubit(repo, SessionExpiry());
  });
  tearDown(() => session.close());

  LoginCubit build() => LoginCubit(repo, session);

  blocTest<LoginCubit, LoginState>(
    'local validation errors are codes per field',
    build: build,
    act: (cubit) => cubit.submit(email: 'nope', password: '123'),
    expect: () => const [
      LoginState.failure(
        fieldErrors: {
          Credentials.emailField: [CredentialsError.emailInvalid],
          Credentials.passwordField: [CredentialsError.passwordTooShort],
        },
      ),
    ],
  );

  group('invalid input never reaches the server', () {
    late _MockAuthRepo mock;
    setUp(() => mock = _MockAuthRepo());

    blocTest<LoginCubit, LoginState>(
      'no repo call',
      build: () => LoginCubit(mock, session),
      act: (cubit) => cubit.submit(email: '', password: ''),
      verify: (_) => verifyZeroInteractions(mock),
    );

    blocTest<LoginCubit, LoginState>(
      'valid input is sent with the cleaned email',
      setUp: () {
        registerFallbackValue(
          Credentials.validate(
            email: 'a@b.co',
            password: '12345678',
          ).valueOrNull,
        );
        when(
          () => mock.login(any()),
        ).thenAnswer((_) async => const Failure(ApiError(ApiErrorType.server)));
      },
      build: () => LoginCubit(mock, session),
      act: (cubit) =>
          cubit.submit(email: ' Worker@demo.local', password: 'Worker123!'),
      verify: (_) {
        final sent =
            verify(() => mock.login(captureAny())).captured.single
                as Credentials;
        expect(sent.email, 'worker@demo.local');
        expect(sent.password, 'Worker123!');
      },
    );
  });

  blocTest<LoginCubit, LoginState>(
    'editing a field clears its error only',
    build: build,
    act: (cubit) async {
      await cubit.submit(email: '', password: '');
      cubit
        ..edited(Credentials.emailField)
        ..edited('unrelated')
        ..edited(Credentials.passwordField);
    },
    expect: () => const [
      LoginState.failure(
        fieldErrors: {
          Credentials.emailField: [CredentialsError.emailRequired],
          Credentials.passwordField: [CredentialsError.passwordRequired],
        },
      ),
      LoginState.failure(
        fieldErrors: {
          Credentials.passwordField: [CredentialsError.passwordRequired],
        },
      ),
      LoginState.initial(),
    ],
  );

  blocTest<LoginCubit, LoginState>(
    'wrong credentials show the server message on email',
    build: build,
    act: (cubit) =>
        cubit.submit(email: DemoAccounts.workerEmail, password: 'WrongPass!'),
    expect: () => const [
      LoginState.submitting(),
      LoginState.failure(
        fieldErrors: {
          'email': [FakeAuthRepo.wrongCredentialsMessage],
        },
      ),
    ],
    verify: (_) => expect(session.state.user, isNull),
  );

  blocTest<LoginCubit, LoginState>(
    'a super admin gets the dashboard-only failure and no session',
    build: build,
    act: (cubit) => cubit.submit(
      email: DemoAccounts.superAdminEmail,
      password: DemoAccounts.superAdminPassword,
    ),
    expect: () => const [
      LoginState.submitting(),
      LoginState.failure(error: AuthRepo.dashboardOnlyError),
    ],
    verify: (_) => expect(session.state.user, isNull),
  );

  blocTest<LoginCubit, LoginState>(
    'a stopped account is a form-level failure and no session',
    setUp: () => repo.disabled.add(DemoAccounts.workerEmail),
    build: build,
    act: (cubit) => cubit.submit(
      email: DemoAccounts.workerEmail,
      password: DemoAccounts.workerPassword,
    ),
    expect: () => [
      const LoginState.submitting(),
      isA<LoginFailure>().having(
        (s) => s.error?.code,
        'code',
        ApiCodes.accountDisabled,
      ),
    ],
    verify: (_) => expect(session.state.user, isNull),
  );

  blocTest<LoginCubit, LoginState>(
    'opens on the reason the session ended; editing clears it',
    setUp: () async {
      session.signedIn(DemoAccounts.all.first.user);
      await session.expire(SessionEnd.accountDisabled);
    },
    build: build,
    act: (cubit) {
      expect(cubit.state.error, AuthRepo.accountDisabledError);
      cubit.edited(Credentials.emailField);
    },
    expect: () => const [LoginState.initial()],
  );

  blocTest<LoginCubit, LoginState>(
    'offline is a form-level failure that clears on edit',
    setUp: () => repo.offline = true,
    build: build,
    act: (cubit) async {
      await cubit.submit(
        email: DemoAccounts.workerEmail,
        password: DemoAccounts.workerPassword,
      );
      cubit.edited(Credentials.passwordField);
    },
    expect: () => const [
      LoginState.submitting(),
      LoginState.failure(error: ApiError(ApiErrorType.network)),
      LoginState.initial(),
    ],
  );

  blocTest<LoginCubit, LoginState>(
    'success signs the user in; a second tap while submitting is ignored',
    build: build,
    act: (cubit) async {
      final pending = cubit.submit(
        email: DemoAccounts.adminEmail,
        password: DemoAccounts.adminPassword,
      );
      expect(cubit.state, const LoginState.submitting());
      await cubit.submit(email: 'x', password: 'y');
      await pending;
    },
    expect: () => const [LoginState.submitting(), LoginState.success()],
    verify: (_) {
      expect(session.state.user?.email, DemoAccounts.adminEmail);
      expect(session.state.user, isA<AppUserModel>());
    },
  );

  test('the state helpers read every variant', () {
    const failure = LoginState.failure(
      fieldErrors: {
        'email': ['x'],
      },
      error: ApiError(ApiErrorType.server),
    );
    expect(failure.fieldErrors, {
      'email': ['x'],
    });
    expect(failure.error?.type, ApiErrorType.server);
    expect(failure.isSubmitting, isFalse);
    expect(const LoginState.submitting().isSubmitting, isTrue);
    expect(const LoginState.initial().fieldErrors, isEmpty);
    expect(const LoginState.success().error, isNull);
  });
}
