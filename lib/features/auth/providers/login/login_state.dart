import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'login_state.freezed.dart';

/// State of the login form.
@freezed
sealed class LoginState with _$LoginState {
  /// Nothing sent yet, or the last errors were cleared by editing.
  const factory initial() = LoginInitial;

  const factory submitting() = LoginSubmitting;

  /// Signed in; the router leaves the login screen.
  const factory success() = LoginSuccess;

  /// [fieldErrors]: field name to error codes (local) or Arabic messages
  /// (server). [error]: a failure that belongs to no field (offline,
  /// server down).
  const factory failure({
    @Default(<String, List<String>>{}) Map<String, List<String>> fieldErrors,
    ApiError? error,
  }) = LoginFailure;

  const new _();

  bool get isSubmitting => this is LoginSubmitting;

  Map<String, List<String>> get fieldErrors => switch (this) {
    LoginFailure(:final fieldErrors) => fieldErrors,
    _ => const {},
  };

  ApiError? get error => switch (this) {
    LoginFailure(:final error) => error,
    _ => null,
  };
}
