import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';

/// Signs a user in and out. The token is stored by the implementation and
/// never leaves the data layer.
abstract interface class Authenticator {
  /// A wrong email or password is a `ValidationFailure`.
  Future<Result<AppUser>> signIn(Credentials credentials);

  /// Always ends the local session, even if the server cannot be reached.
  Future<Result<void>> signOut();
}

/// Reads the session that is already stored on the device.
abstract interface class SessionReader {
  /// The signed-in user, or `null` when there is no valid session (no
  /// token, or the server answered 401). Network problems are failures so
  /// the app can offer a retry instead of signing the user out.
  Future<Result<AppUser?>> currentUser();
}

/// One implementation serves both capabilities (fake or API); callers
/// depend on [Authenticator] or [SessionReader] only.
abstract interface class AuthRepository implements Authenticator, SessionReader;
