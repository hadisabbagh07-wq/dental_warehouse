import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:meta/meta.dart';

/// Error codes for local sign-in validation. Presentation maps each code
/// to Arabic copy; server messages (already Arabic) are shown as sent.
abstract final class CredentialsError {
  static const emailRequired = 'email_required';
  static const emailInvalid = 'email_invalid';
  static const passwordRequired = 'password_required';
  static const passwordTooShort = 'password_too_short';
}

/// A validated email and password, ready to send to the server.
@immutable
final class Credentials {
  const new _(this.email, this.password);

  static const emailField = 'email';
  static const passwordField = 'password';
  static const minPasswordLength = 8;

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// Trimmed and lower-cased.
  final String email;

  /// Kept exactly as typed.
  final String password;

  /// Checks the email format and the password length. Field errors use
  /// [emailField] and [passwordField] with [CredentialsError] codes.
  static Result<Credentials> validate({
    required String email,
    required String password,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final errors = <String, List<String>>{
      if (cleanEmail.isEmpty)
        emailField: [CredentialsError.emailRequired]
      else if (!_emailPattern.hasMatch(cleanEmail))
        emailField: [CredentialsError.emailInvalid],
      if (password.isEmpty)
        passwordField: [CredentialsError.passwordRequired]
      else if (password.length < minPasswordLength)
        passwordField: [CredentialsError.passwordTooShort],
    };
    if (errors.isNotEmpty) return Err(ValidationFailure(fieldErrors: errors));
    return Success(Credentials._(cleanEmail, password));
  }

  @override
  String toString() => 'Credentials($email, ****)';
}
