import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';

/// Validates the input locally, then signs in.
final class SignIn {
  const new(this._authenticator);

  final Authenticator _authenticator;

  Future<Result<AppUser>> call({
    required String email,
    required String password,
  }) {
    return switch (Credentials.validate(email: email, password: password)) {
      Success(:final value) => _authenticator.signIn(value),
      Err(:final failure) => Future.syncValue(Err(failure)),
    };
  }
}
