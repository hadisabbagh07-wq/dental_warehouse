import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'session_state.freezed.dart';

/// Who is signed in, for the whole app.
@freezed
sealed class SessionState with _$SessionState {
  /// Checking the session stored on the device (splash).
  const factory restoring() = SessionRestoringState;

  const factory signedIn(AppUserModel user) = SessionSignedInState;

  /// [reason]: why the server ended the session, for the login screen to
  /// say (`account_disabled`). Null after a normal sign-out or a 401.
  const factory signedOut({ApiError? reason}) = SessionSignedOutState;

  /// The stored session could not be checked (for example offline); the
  /// splash offers a retry.
  const factory failure(ApiError error) = SessionFailureState;

  const new _();

  /// The signed-in user, if any.
  AppUserModel? get user => switch (this) {
    SessionSignedInState(:final user) => user,
    _ => null,
  };
}
