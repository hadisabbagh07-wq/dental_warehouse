import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_state.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_state.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The login form: validates locally (pure business rule), then calls the
/// repo, then tells the session. A factory in `setupDI()`. Opens on the
/// reason the server ended the session, when there is one.
class LoginCubit extends Cubit<LoginState> {
  new(this._repo, this._session)
    : super(switch (_session.state) {
        SessionSignedOutState(:final reason?) => LoginState.failure(
          error: reason,
        ),
        _ => const LoginState.initial(),
      });

  final AuthRepo _repo;
  final SessionCubit _session;

  Future<void> submit({required String email, required String password}) async {
    if (state.isSubmitting) return;
    switch (Credentials.validate(email: email, password: password)) {
      case Invalid(:final fieldErrors):
        // Invalid input never reaches the server.
        emit(LoginState.failure(fieldErrors: fieldErrors));
      case Valid(value: final credentials):
        await _send(credentials);
    }
  }

  Future<void> _send(Credentials credentials) async {
    emit(const LoginState.submitting());
    final result = await _repo.login(credentials);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(const LoginState.success());
        _session.signedIn(data);
      // Wrong email or password (401 invalid_credentials): shown under the
      // email field, like a validation error. Never a session expiry.
      case Failure(:final error) when error.code == ApiCodes.invalidCredentials:
        emit(
          LoginState.failure(
            fieldErrors: {
              Credentials.emailField: [?error.message],
            },
          ),
        );
      case Failure(:final error)
          when error.type == ApiErrorType.validation &&
              error.fieldErrors.isNotEmpty:
        emit(LoginState.failure(fieldErrors: error.fieldErrors));
      case Failure(:final error):
        emit(LoginState.failure(error: error));
    }
  }

  /// Errors clear as soon as the user edits the field.
  void edited(String field) {
    final current = state;
    if (current is! LoginFailure) return;
    if (!current.fieldErrors.containsKey(field) && current.error == null) {
      return;
    }
    final remaining = {...current.fieldErrors}..remove(field);
    emit(
      remaining.isEmpty
          ? const LoginState.initial()
          : LoginState.failure(fieldErrors: remaining),
    );
  }
}
