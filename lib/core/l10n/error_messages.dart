import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// Arabic copy for errors. Server messages arrive in Arabic and are shown
/// as sent; local codes (for example [CredentialsError]) are translated.
extension ErrorMessages on AppLocalizations {
  String fieldError(String codeOrMessage) => switch (codeOrMessage) {
    CredentialsError.emailRequired => emailRequired,
    CredentialsError.emailInvalid => emailInvalid,
    CredentialsError.passwordRequired => passwordRequired,
    CredentialsError.passwordTooShort => passwordTooShort,
    _ => codeOrMessage,
  };

  /// By [ApiError.type], never by comparing message strings.
  String errorMessage(ApiError error) => switch (error) {
    ApiError(type: ApiErrorType.network) => noConnectionTryAgain,
    ApiError(type: ApiErrorType.timeout || ApiErrorType.server) => serverError,
    ApiError(type: ApiErrorType.validation, :final message?) => message,
    _ => unexpectedError,
  };
}
