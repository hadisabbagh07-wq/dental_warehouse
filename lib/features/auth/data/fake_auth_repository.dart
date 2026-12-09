import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:meta/meta.dart';

/// A demo account the fake backend accepts.
@immutable
final class FakeAccount {
  const new({required this.password, required this.user});

  final String password;
  final AppUser user;
}

/// The demo accounts shown on the login screen in dev builds.
abstract final class DemoAccounts {
  static const workerEmail = 'worker@demo.local';
  static const workerPassword = 'Worker123!';
  static const adminEmail = 'admin@demo.local';
  static const adminPassword = 'Admin123!';

  static final List<FakeAccount> all = [
    FakeAccount(
      password: workerPassword,
      user: AppUser(
        id: const UserId(1),
        name: 'سامر الخطيب',
        email: workerEmail,
        role: Role.worker,
        permissions: defaultPermissionsFor(Role.worker),
      ),
    ),
    FakeAccount(
      password: adminPassword,
      user: AppUser(
        id: const UserId(2),
        name: 'رامي الحلبي',
        email: adminEmail,
        role: Role.admin,
        permissions: defaultPermissionsFor(Role.admin),
      ),
    ),
  ];
}

/// In-memory backend with the same contract as `ApiAuthRepository`
/// (shared contract tests), including its failures.
final class FakeAuthRepository implements AuthRepository {
  new({
    required this._tokens,
    List<FakeAccount>? accounts,
    this.latency = const Duration(milliseconds: 600),
  }) : _accounts = accounts ?? DemoAccounts.all;

  /// The message Laravel sends for wrong credentials (422 on `email`).
  static const wrongCredentialsMessage =
      'البريد الإلكتروني أو كلمة المرور غير صحيحة';

  final TokenService _tokens;
  final List<FakeAccount> _accounts;

  /// Simulated network delay, so loading states are visible.
  final Duration latency;

  /// When true every server call fails with [NetworkFailure].
  bool offline = false;

  Future<Failure?> _network() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return offline ? const NetworkFailure() : null;
  }

  static String _tokenFor(AppUser user) => 'fake-token-${user.id.value}';

  @override
  Future<Result<AppUser>> signIn(Credentials credentials) async {
    if (await _network() case final failure?) return Err(failure);
    final account = _accounts
        .where(
          (a) =>
              a.user.email == credentials.email &&
              a.password == credentials.password,
        )
        .firstOrNull;
    if (account == null) {
      return const Err(
        ValidationFailure(
          fieldErrors: {
            Credentials.emailField: [wrongCredentialsMessage],
          },
          message: wrongCredentialsMessage,
        ),
      );
    }
    await _tokens.write(_tokenFor(account.user));
    return Success(account.user);
  }

  @override
  Future<Result<void>> signOut() async {
    await _network();
    await _tokens.clear();
    return const Success(null);
  }

  @override
  Future<Result<AppUser?>> currentUser() async {
    final token = await _tokens.read();
    if (token == null) return const Success(null);
    if (await _network() case final failure?) return Err(failure);
    final user = _accounts
        .map((a) => a.user)
        .where((u) => _tokenFor(u) == token)
        .firstOrNull;
    if (user == null) await _tokens.clear();
    return Success(user);
  }
}
