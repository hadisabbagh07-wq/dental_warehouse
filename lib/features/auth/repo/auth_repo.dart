import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// Signs a user in and out, and reads the stored session. Two
/// implementations honor the same contract (shared tests): `AuthRepoImpl`
/// (Retrofit) and `FakeAuthRepo` (demo accounts). The token is stored by
/// the implementation and never leaves the data layer. Never throws.
abstract interface class AuthRepo {
  /// A wrong email or password is a 401 [ApiErrorType.unauthorized] error
  /// with code [ApiCodes.invalidCredentials] (never a session expiry). A
  /// `super_admin` gets [dashboardOnlyError]: the token is revoked and
  /// nothing is stored. A stopped account gets a 403 with code
  /// [ApiCodes.accountDisabled].
  Future<ApiResult<AppUserModel>> login(Credentials credentials);

  /// The failure of a `super_admin` login (ADR-0005).
  static const dashboardOnlyError = ApiError(
    ApiErrorType.permission,
    code: ApiCodes.dashboardOnly,
  );

  /// The dashboard stopped this account (`403 account_disabled`).
  static const accountDisabledError = ApiError(
    ApiErrorType.permission,
    statusCode: 403,
    code: ApiCodes.accountDisabled,
  );

  /// Always ends the local session, even if the server cannot be reached.
  Future<ApiResult<void>> logout();

  /// The signed-in user, or `null` when there is no valid session (no
  /// token, or the server answered 401). Network problems are failures so
  /// the app can offer a retry instead of signing the user out. A stopped
  /// account is a failure too ([ApiCodes.accountDisabled]), and its token
  /// is cleared.
  Future<ApiResult<AppUserModel?>> currentUser();
}
