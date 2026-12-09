import 'dart:async';

import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_cubit.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_app.dart';

/// A fake auth backend (no latency) wired like `setupDI()` does it: config,
/// token service, session expiry, [AuthRepo], the app-wide [SessionCubit]
/// and the [LoginCubit] factory, registered in get_it. `testScope(auth:)`
/// calls [install]; get_it is reset when the test ends.
final class AuthHarness {
  new({String? token})
    : tokens = InMemoryTokenService(token),
      expiry = SessionExpiry(),
      _repoOverride = null {
    repo = FakeAuthRepo(tokens: tokens, latency: Duration.zero);
  }

  new _(this.tokens, this.expiry, this._repoOverride, FakeAuthRepo fake) {
    repo = fake;
  }

  final InMemoryTokenService tokens;
  final SessionExpiry expiry;
  final AuthRepo? _repoOverride;

  /// The default fake; tests flip `repo.offline`.
  late final FakeAuthRepo repo;

  /// The session of the last [install].
  late SessionCubit session;

  /// Same token store, a different repo (for example a slow one).
  AuthHarness withRepo(AuthRepo other) =>
      AuthHarness._(tokens, expiry, other, repo);

  /// Registers everything in get_it and, unless [restore] is false,
  /// restores the stored session after the first frame: like the app, the
  /// first frame is the splash (real start-up has I/O latency), so the
  /// splash -> home transition matches the golden images.
  SessionCubit install(AppConfig config, {bool restore = true}) {
    final authRepo = _repoOverride ?? repo;
    sl.allowReassignment = true;
    addTearDown(sl.reset);
    session = SessionCubit(authRepo, expiry);
    sl
      ..registerSingleton<AppConfig>(config)
      ..registerSingleton<TokenService>(tokens)
      ..registerSingleton<SessionExpiry>(expiry)
      ..registerSingleton<AuthRepo>(authRepo)
      ..registerSingleton<SessionCubit>(session)
      ..registerFactory<LoginCubit>(() => LoginCubit(authRepo, session));
    if (restore) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(session.restore()),
      );
    }
    return session;
  }

  /// Riverpod bridge (until PR 14): the same token store and expiry.
  List<Override> get overrides => [
    tokenStoreProvider.overrideWithValue(tokens),
    sessionExpiryProvider.overrideWithValue(expiry),
  ];

  static AppConfig devConfig({bool fake = true}) => fake
      ? fakeConfig()
      : AppConfig.resolve(
          flavor: Flavor.dev,
          apiBaseUrl: 'https://api.example.com',
          useFakeData: false,
        );
}
