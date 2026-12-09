import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';

/// Finds the user of a session stored on the device, at app start.
final class RestoreSession {
  const new(this._reader);

  final SessionReader _reader;

  Future<Result<AppUser?>> call() => _reader.currentUser();
}
