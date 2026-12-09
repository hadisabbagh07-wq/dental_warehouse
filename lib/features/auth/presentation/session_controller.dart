import 'dart:async';

import 'package:dental_warehouse/core/error/failure_exception.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/features/auth/auth_providers.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'session_controller.g.dart';

/// The splash asks the user to retry; Riverpod must not retry silently
/// behind the error screen.
Duration? _noRetry(int retryCount, Object error) => null;

/// Who is signed in, for the whole app.
///
/// - loading: restoring the stored session at start-up (splash).
/// - data(null): signed out.
/// - data(user): signed in.
/// - error([FailureException]): the session could not be checked (for
///   example offline); the splash offers a retry.
@Riverpod(keepAlive: true, retry: _noRetry)
class SessionController extends _$SessionController {
  @override
  Future<AppUser?> build() async {
    final subscription = ref
        .watch(sessionExpiryProvider)
        .events
        .listen((_) => unawaited(expire()));
    ref.onDispose(subscription.cancel);

    return switch (await ref.read(restoreSessionProvider)()) {
      Success(:final value) => value,
      Err(:final failure) => throw FailureException(failure),
    };
  }

  /// Tries to restore the session again (splash retry).
  Future<void> retry() async {
    state = const AsyncLoading();
    ref.invalidateSelf();
    await future.catchError((Object _) => null);
  }

  /// Called by the login flow once the server accepted the credentials.
  void signedIn(AppUser user) => state = AsyncData(user);

  /// Signs out on the server (best effort) and on the device.
  Future<void> signOut() async {
    await ref.read(signOutProvider)();
    state = const AsyncData(null);
  }

  /// The server rejected the token on a normal request (HTTP 401).
  Future<void> expire() async {
    if (state.value == null) return;
    await signOut();
  }
}
