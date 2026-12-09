import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/failure_exception.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_app.dart';
import 'auth_test_scope.dart';

ProviderContainer containerFor(AuthHarness h) {
  final c = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(fakeConfig()),
      ...h.overrides,
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('no stored token: signed out', () async {
    final c = containerFor(AuthHarness());
    expect(await c.read(sessionControllerProvider.future), isNull);
  });

  test('a stored token restores the user', () async {
    final c = containerFor(AuthHarness(token: 'fake-token-2'));
    final user = await c.read(sessionControllerProvider.future);
    expect(user?.role, Role.admin);
  });

  test('offline at start-up is an error the splash can retry', () async {
    final h = AuthHarness(token: 'fake-token-1')..repo.offline = true;
    final c = containerFor(h);
    final sub = c.listen(sessionControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(sessionControllerProvider.future),
      throwsA(
        isA<FailureException>().having(
          (e) => e.failure,
          'failure',
          const NetworkFailure(),
        ),
      ),
    );

    h.repo.offline = false;
    await c.read(sessionControllerProvider.notifier).retry();
    expect(c.read(sessionControllerProvider).value?.role, Role.worker);
  });

  test('signedIn and signOut update the session and the token', () async {
    final h = AuthHarness(token: 'fake-token-1');
    final c = containerFor(h);
    final sub = c.listen(sessionControllerProvider, (_, _) {});
    addTearDown(sub.close);
    final user = await c.read(sessionControllerProvider.future);
    expect(user, isNotNull);

    await c.read(sessionControllerProvider.notifier).signOut();
    expect(c.read(sessionControllerProvider).value, isNull);
    expect(await h.tokens.read(), isNull);

    c.read(sessionControllerProvider.notifier).signedIn(user!);
    expect(c.read(sessionControllerProvider).value, user);
  });

  test('a 401 on a normal request signs the user out', () async {
    final h = AuthHarness(token: 'fake-token-2');
    final c = containerFor(h);
    final sub = c.listen(sessionControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(sessionControllerProvider.future);

    c.read(sessionExpiryProvider).notify();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(sessionControllerProvider).value, isNull);
    expect(await h.tokens.read(), isNull);
  });

  test('a 401 while signed out does nothing', () async {
    final c = containerFor(AuthHarness());
    final sub = c.listen(sessionControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(sessionControllerProvider.future);
    await c.read(sessionControllerProvider.notifier).expire();
    expect(c.read(sessionControllerProvider).value, isNull);
  });
}
