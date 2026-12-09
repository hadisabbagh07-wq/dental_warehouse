import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';

/// Ends the session on the server (best effort) and on the device.
final class SignOut {
  const new(this._authenticator);

  final Authenticator _authenticator;

  Future<Result<void>> call() => _authenticator.signOut();
}
