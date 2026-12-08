import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';

/// Arabic copy for auth errors. Server messages arrive in Arabic and are
/// shown as sent; local codes from [CredentialsError] are translated.
extension AuthMessages on AppLocalizations {
  String fieldError(String codeOrMessage) => switch (codeOrMessage) {
    CredentialsError.emailRequired => emailRequired,
    CredentialsError.emailInvalid => emailInvalid,
    CredentialsError.passwordRequired => passwordRequired,
    CredentialsError.passwordTooShort => passwordTooShort,
    _ => codeOrMessage,
  };

  String failureMessage(Failure failure) => switch (failure) {
    NetworkFailure(kind: NetworkFailureKind.noConnection) =>
      noConnectionTryAgain,
    NetworkFailure() => serverError,
    ValidationFailure(:final message?) => message,
    _ => unexpectedError,
  };
}
