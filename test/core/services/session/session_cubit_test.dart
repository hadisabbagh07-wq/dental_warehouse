import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_state.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:flutter_test/flutter_test.dart';

final AppUserModel _worker = DemoAccounts.all.first.user;
final AppUserModel _admin = DemoAccounts.all[1].user;

void main() {
  late InMemoryTokenService tokens;
  late FakeAuthRepo repo;
  late SessionExpiry expiry;

  void withToken(String? token) {
    tokens = InMemoryTokenService(token);
    repo = FakeAuthRepo(tokens: tokens, latency: Duration.zero);
    expiry = SessionExpiry();
  }

  SessionCubit build() => SessionCubit(repo, expiry);

  test('starts restoring', () {
    withToken(null);
    expect(build().state, const SessionState.restoring());
  });

  group('restore', () {
    blocTest<SessionCubit, SessionState>(
      'no stored token: signed out',
      setUp: () => withToken(null),
      build: build,
      act: (cubit) => cubit.restore(),
      expect: () => const [SessionState.restoring(), SessionState.signedOut()],
    );

    blocTest<SessionCubit, SessionState>(
      'a stored token restores the user',
      setUp: () => withToken('fake-token-2'),
      build: build,
      act: (cubit) => cubit.restore(),
      expect: () => [
        const SessionState.restoring(),
        SessionState.signedIn(_admin),
      ],
      verify: (cubit) => expect(cubit.state.user?.role, Role.admin),
    );

    blocTest<SessionCubit, SessionState>(
      'offline at start-up is a failure the splash can retry, no silent '
      'retry',
      setUp: () => withToken('fake-token-1'),
      build: build,
      act: (cubit) async {
        repo.offline = true;
        await cubit.restore();
        repo.offline = false;
        await cubit.restore();
      },
      expect: () => [
        const SessionState.restoring(),
        const SessionState.failure(ApiError(ApiErrorType.network)),
        const SessionState.restoring(),
        SessionState.signedIn(_worker),
      ],
    );

    blocTest<SessionCubit, SessionState>(
      'an unknown stored token is cleared and signs out',
      setUp: () => withToken('fake-token-99'),
      build: build,
      act: (cubit) => cubit.restore(),
      expect: () => const [SessionState.restoring(), SessionState.signedOut()],
      verify: (_) async => expect(await tokens.read(), isNull),
    );
  });

  blocTest<SessionCubit, SessionState>(
    'signedIn and signOut update the session and the token',
    setUp: () => withToken('fake-token-1'),
    build: build,
    act: (cubit) async {
      await cubit.restore();
      await cubit.signOut();
      cubit.signedIn(_worker);
    },
    expect: () => [
      const SessionState.restoring(),
      SessionState.signedIn(_worker),
      const SessionState.signedOut(),
      SessionState.signedIn(_worker),
    ],
    verify: (_) async => expect(await tokens.read(), isNull),
  );

  blocTest<SessionCubit, SessionState>(
    'a 401 on a normal request signs the user out',
    setUp: () => withToken('fake-token-2'),
    build: build,
    act: (cubit) async {
      await cubit.restore();
      expiry.notify(SessionEnd.expired);
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => [
      const SessionState.restoring(),
      SessionState.signedIn(_admin),
      const SessionState.signedOut(),
    ],
    verify: (_) async => expect(await tokens.read(), isNull),
  );

  blocTest<SessionCubit, SessionState>(
    'a stopped account signs the user out and says why; a 401 that comes '
    'with it changes nothing',
    setUp: () => withToken('fake-token-2'),
    build: build,
    act: (cubit) async {
      await cubit.restore();
      expiry
        ..notify(SessionEnd.accountDisabled)
        ..notify(SessionEnd.expired);
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => [
      const SessionState.restoring(),
      SessionState.signedIn(_admin),
      const SessionState.signedOut(reason: AuthRepo.accountDisabledError),
    ],
    verify: (_) async => expect(await tokens.read(), isNull),
  );

  blocTest<SessionCubit, SessionState>(
    'a stopped account at start-up: signed out with the reason, no retry',
    setUp: () {
      withToken('fake-token-1');
      repo.disabled.add(DemoAccounts.workerEmail);
    },
    build: build,
    act: (cubit) => cubit.restore(),
    expect: () => [
      const SessionState.restoring(),
      isA<SessionSignedOutState>().having(
        (s) => s.reason?.code,
        'reason',
        ApiCodes.accountDisabled,
      ),
    ],
    verify: (_) async => expect(await tokens.read(), isNull),
  );

  blocTest<SessionCubit, SessionState>(
    'a 401 while signed out does nothing',
    setUp: () => withToken(null),
    build: build,
    act: (cubit) async {
      await cubit.restore();
      await cubit.expire(SessionEnd.expired);
    },
    expect: () => const [SessionState.restoring(), SessionState.signedOut()],
  );

  test('closing stops listening to session expiry', () async {
    withToken('fake-token-2');
    final cubit = build();
    await cubit.restore();
    await cubit.close();
    expiry.notify(SessionEnd.expired);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.user, isA<AppUserModel>());
  });
}
