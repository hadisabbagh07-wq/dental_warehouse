import 'dart:async';

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/session/session_state.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The app-wide session (a lazy singleton in `setupDI()`). It lives in
/// `core/services` because the router, the shell, settings and the login
/// flow all need it, and no feature may import another feature's
/// `providers/` (CLAUDE.md v2 section 3).
///
/// Starts in [SessionRestoringState]; [restore] runs once at start-up.
/// A 401 on a normal request ([SessionExpiry]) signs the user out.
class SessionCubit extends Cubit<SessionState> {
  new(this._repo, SessionExpiry expiry)
    : super(const SessionState.restoring()) {
    _expirySubscription = expiry.events.listen((_) => unawaited(expire()));
  }

  final AuthRepo _repo;
  late final StreamSubscription<void> _expirySubscription;

  /// Reads the stored session. Called at start-up and by the splash's
  /// retry; never retries by itself.
  Future<void> restore() async {
    emit(const SessionState.restoring());
    final result = await _repo.currentUser();
    if (isClosed) return;
    emit(switch (result) {
      Success(data: final user?) => SessionState.signedIn(user),
      Success() => const SessionState.signedOut(),
      Failure(:final error) => SessionState.failure(error),
    });
  }

  /// Called by the login flow once the server accepted the credentials.
  void signedIn(AppUserModel user) => emit(SessionState.signedIn(user));

  /// Signs out on the server (best effort) and on the device.
  Future<void> signOut() async {
    await _repo.logout();
    if (!isClosed) emit(const SessionState.signedOut());
  }

  /// The server rejected the token on a normal request (HTTP 401).
  Future<void> expire() async {
    if (state.user == null) return;
    await signOut();
  }

  @override
  Future<void> close() async {
    await _expirySubscription.cancel();
    await super.close();
  }
}
