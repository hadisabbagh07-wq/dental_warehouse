import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/auth/auth_providers.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'login_controller.freezed.dart';
part 'login_controller.g.dart';

/// State of the login form.
@freezed
abstract class LoginState with _$LoginState {
  const factory({
    @Default(false) bool submitting,

    /// Field name to error codes (local) or Arabic messages (server).
    @Default(<String, List<String>>{}) Map<String, List<String>> fieldErrors,

    /// A failure that belongs to no field (offline, server down).
    Failure? failure,
  }) = _LoginState;
}

@riverpod
class LoginController extends _$LoginController {
  @override
  LoginState build() => const LoginState();

  Future<void> submit({required String email, required String password}) async {
    if (state.submitting) return;
    state = const LoginState(submitting: true);
    final result = await ref.read(signInProvider)(
      email: email,
      password: password,
    );
    if (!ref.mounted) return;
    switch (result) {
      case Success(:final value):
        state = const LoginState();
        ref.read(sessionControllerProvider.notifier).signedIn(value);
      case Err(:final ValidationFailure failure)
          when failure.fieldErrors.isNotEmpty:
        state = LoginState(fieldErrors: failure.fieldErrors);
      case Err(:final failure):
        state = LoginState(failure: failure);
    }
  }

  /// Errors clear as soon as the user edits the field.
  void edited(String field) {
    if (!state.fieldErrors.containsKey(field) && state.failure == null) return;
    state = state.copyWith(
      fieldErrors: {...state.fieldErrors}..remove(field),
      failure: null,
    );
  }
}
